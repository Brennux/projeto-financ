import { NextResponse } from "next/server";
import prisma from "@/lib/prisma";
import { getOptionalSession } from "@/lib/auth/dal";
import { getCartao, getFatura, getResumoDosCartoes } from "@/lib/cartoes/server";
import { chaveDoMes, lerMesDaFatura, mesDaFaturaAtual } from "@/lib/cartoes/fatura";
import { somarMeses } from "@/lib/periodo/mes";
import { cartaoParaMobile, erro, lerCorpo, naoAutenticado, respostaDaAcao } from "@/lib/api/mobile";
import { excluirCartao, salvarCartao } from "@/app/actions/cartoes";
import type { CartaoInput } from "@/lib/validation/cartao";

type Params = { params: Promise<{ id: string }> };

/**
 * Pagina do cartao: GET /api/mobile/cartoes/:id?mes=YYYY-MM
 * `mes` e o mes do VENCIMENTO da fatura; sem ele (ou invalido), a fatura atual.
 */
export async function GET(request: Request, { params }: Params) {
  const session = await getOptionalSession();
  if (!session) return naoAutenticado();

  const { id } = await params;

  try {
    const cartao = await getCartao(session.householdId, id);
    if (!cartao) return erro("Cartão não encontrado", 404);

    const mesAtual = mesDaFaturaAtual(cartao);
    const mes = lerMesDaFatura(new URL(request.url).searchParams.get("mes")) ?? mesAtual;
    const chave = chaveDoMes(mes);

    const [fatura, resumos, totalLancamentos] = await Promise.all([
      getFatura(session.householdId, cartao, mes),
      getResumoDosCartoes(session.householdId, true),
      prisma.transaction.count({ where: { cartaoId: cartao.id } }),
    ]);
    const resumo = resumos.find((r) => r.id === cartao.id)!;

    return NextResponse.json({
      cartao: cartaoParaMobile(resumo),
      fatura,
      navegacao: {
        mesAtual: chaveDoMes(mesAtual),
        anterior: somarMeses(chave, -1),
        proxima: somarMeses(chave, 1),
        ehAtual: chave === chaveDoMes(mesAtual),
      },
      temLancamentos: totalLancamentos > 0,
    });
  } catch (err) {
    console.error(err);
    return erro("Erro ao carregar o cartão", 500);
  }
}

/** Editar: PATCH /api/mobile/cartoes/:id com o cartao inteiro (mesmo corpo do POST). */
export async function PATCH(request: Request, { params }: Params) {
  const session = await getOptionalSession();
  if (!session) return naoAutenticado();

  const { id } = await params;
  const corpo = await lerCorpo(request);
  if (!corpo) return erro("Dados inválidos.");

  try {
    return respostaDaAcao(await salvarCartao(id, corpo as unknown as CartaoInput));
  } catch (err) {
    console.error(err);
    return erro("Erro ao salvar o cartão", 500);
  }
}

/** So exclui cartao sem lancamentos (com historico, o caminho e arquivar). */
export async function DELETE(_request: Request, { params }: Params) {
  const session = await getOptionalSession();
  if (!session) return naoAutenticado();

  const { id } = await params;
  try {
    return respostaDaAcao(await excluirCartao(id));
  } catch (err) {
    console.error(err);
    return erro("Erro ao excluir o cartão", 500);
  }
}
