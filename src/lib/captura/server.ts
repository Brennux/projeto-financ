import "server-only";
import prisma from "@/lib/prisma";
import { ehViolacaoDeUnicidade } from "@/lib/prisma-erros";
import { getCartoes, registrarLancamento } from "@/lib/cartoes/server";
import { regrasDoHousehold } from "@/lib/categorias/server";
import { formatCurrencyBRL } from "@/lib/format";
import { extractCategoria } from "@/lib/parser/categoria";
import { normalize } from "@/lib/parser/normalize";
import { hojeNoApp } from "@/lib/recorrencias/datas";
import { chaveDoCabecalho, hashDaChave, novaChave, sufixoDaChave } from "./chave";
import { campoDoCorpo, cartaoDaCarteira, idsDaCaptura, lerValor, textoDoCampo } from "./compra";

export interface DonoDaChave {
  userId: string;
  householdId: string;
}

export interface StatusDaChave {
  sufixo: string;
  criadaEm: string;
  /** Ultima vez que o iPhone falou com o Financ usando a chave (mesmo que a compra tenha sido recusada). */
  ultimoUsoEm: string | null;
}

/** Cria (ou substitui) a chave da pessoa. O texto da chave so existe aqui: no banco fica o hash. */
export async function gerarChave(userId: string): Promise<{ chave: string; status: StatusDaChave }> {
  const chave = novaChave();
  const dados = { hash: hashDaChave(chave), sufixo: sufixoDaChave(chave), criadaEm: new Date(), ultimoUsoEm: null };
  await prisma.chaveCaptura.upsert({ where: { userId }, update: dados, create: { userId, ...dados } });
  return { chave, status: { sufixo: dados.sufixo, criadaEm: dados.criadaEm.toISOString(), ultimoUsoEm: null } };
}

export async function revogarChave(userId: string): Promise<void> {
  await prisma.chaveCaptura.deleteMany({ where: { userId } });
}

export async function getStatusDaChave(userId: string): Promise<StatusDaChave | null> {
  const chave = await prisma.chaveCaptura.findUnique({ where: { userId } });
  if (!chave) return null;
  return {
    sufixo: chave.sufixo,
    criadaEm: chave.criadaEm.toISOString(),
    ultimoUsoEm: chave.ultimoUsoEm?.toISOString() ?? null,
  };
}

/** De quem e a chave do cabecalho Authorization; null se faltar, for invalida ou tiver sido revogada. */
export async function donoDaChave(authorization: string | null): Promise<DonoDaChave | null> {
  const chave = chaveDoCabecalho(authorization);
  if (!chave) return null;
  const registro = await prisma.chaveCaptura.findUnique({
    where: { hash: hashDaChave(chave) },
    select: { id: true, userId: true, user: { select: { householdId: true } } },
  });
  if (!registro) return null;
  await prisma.chaveCaptura.updateMany({ where: { id: registro.id }, data: { ultimoUsoEm: new Date() } });
  return { userId: registro.userId, householdId: registro.user.householdId };
}

export interface ResultadoCaptura {
  status: 200 | 201 | 400;
  /** Vai inteira pra notificacao do iPhone. */
  mensagem: string;
}

const REPETIDA: ResultadoCaptura = { status: 200, mensagem: "Compra repetida: já estava lançada no Financ." };

/** Lanca uma compra do Apple Pay: { valor, loja, cartao }, como a automacao do iPhone manda. */
export async function registrarCompraCapturada(
  dono: DonoDaChave,
  corpo: Record<string, unknown>,
  agora: Date = new Date(),
): Promise<ResultadoCaptura> {
  const leitura = lerValor(campoDoCorpo(corpo, "valor"));
  if (!leitura.ok) return { status: 400, mensagem: leitura.erro };
  const { valor } = leitura;
  const loja = textoDoCampo(campoDoCorpo(corpo, "loja"));
  const nomeNaCarteira = textoDoCampo(campoDoCorpo(corpo, "cartao"));

  const ids = idsDaCaptura({ userId: dono.userId, valor, loja, cartao: nomeNaCarteira }, agora);
  const repetida = await prisma.transaction.findFirst({ where: { capturaId: { in: ids } }, select: { id: true } });
  if (repetida) return REPETIDA;

  const [cartoes, regras] = await Promise.all([getCartoes(dono.householdId), regrasDoHousehold(dono.householdId)]);
  const cartao = cartaoDaCarteira(nomeNaCarteira, cartoes);
  const categoria = extractCategoria(normalize(loja ?? ""), "despesa", regras);

  try {
    await registrarLancamento({
      householdId: dono.householdId,
      userId: dono.userId,
      tipo: "despesa",
      valorTotal: valor,
      categoria,
      descricao: loja ?? "Compra no Apple Pay",
      dataCompra: hojeNoApp(agora),
      parcelas: 1,
      cartao,
      origem: "apple-pay",
      capturaId: ids[0],
    });
  } catch (err) {
    // Dois avisos ao mesmo tempo: os dois passaram pela consulta acima e o
    // indice unico barrou o segundo.
    if (ehViolacaoDeUnicidade(err)) return REPETIDA;
    throw err;
  }

  const partes = [
    `${formatCurrencyBRL(valor)}${loja ? ` em ${loja}` : ""}`,
    categoria,
    cartao?.nome ?? "sem cartão de crédito",
  ];
  return { status: 201, mensagem: `Lançado: ${partes.join(" · ")}` };
}
