import { createHash } from "node:crypto";
import { escolherCartao, PERGUNTAR_CARTAO } from "@/lib/cartoes/escolha";
import { contemPalavra } from "@/lib/parser/categoria";
import { normalize } from "@/lib/parser/normalize";
import { extractValor } from "@/lib/parser/valor";

// Leitura do que a automacao do iPhone manda -- funcoes puras, sem banco.

const TAMANHO_MAXIMO_TEXTO = 120;

/**
 * Campo do JSON sem ligar pra maiuscula e acento: os nomes sao digitados no
 * teclado do iPhone, que sozinho troca "valor" por "Valor" e "cartao" por
 * "Cartão".
 */
export function campoDoCorpo(corpo: Record<string, unknown>, nome: string): unknown {
  return Object.entries(corpo).find(([chave]) => normalize(chave) === nome)?.[1];
}

/** Texto limpo e curto; null se vier vazio ou de outro tipo. */
export function textoDoCampo(valor: unknown): string | null {
  if (typeof valor !== "string") return null;
  return valor.replace(/\s+/g, " ").trim().slice(0, TAMANHO_MAXIMO_TEXTO).trim() || null;
}

export type LeituraValor = { ok: true; valor: number } | { ok: false; erro: string };

/**
 * Valor da compra: numero ou texto ja formatado ("R$ 25,90"). Na duvida,
 * recusa em vez de lancar errado -- estorno viraria gasto, e 10 dolares
 * virariam 10 reais.
 */
export function lerValor(bruto: unknown): LeituraValor {
  const texto = typeof bruto === "number" ? bruto.toFixed(2) : (textoDoCampo(bruto) ?? "");
  if (!/\d/.test(texto)) {
    return { ok: false, erro: "Financ conectado, mas a compra veio sem valor. Nada foi lançado." };
  }
  if (/[-\u2212]/.test(texto)) {
    return { ok: false, erro: `Valor negativo (${texto}), parece estorno. Nada foi lançado.` };
  }
  if (/[^\d.,\s]/.test(texto.replace(/R\$|BRL/i, ""))) {
    return { ok: false, erro: `Não reconheci "${texto}" como valor em reais. Lance essa compra pelo app.` };
  }
  const lido = extractValor(texto);
  if (!lido) return { ok: false, erro: `Valor inválido (${texto}). Nada foi lançado.` };
  return { ok: true, valor: lido.valor };
}

/**
 * Cartao do Financ que corresponde ao nome que aparece na Carteira. Um nome
 * pode conter o outro ("Nubank Mastercard" x "Nubank", ou "Nubank" x "Nubank
 * Ana"). Sem correspondencia unica devolve null: chutar poria a compra na
 * fatura errada. Debito tambem e null, porque nao entra em fatura.
 */
export function cartaoDaCarteira<T extends { nome: string }>(nomeNaCarteira: string | null, cartoes: T[]): T | null {
  const alvo = normalize(nomeNaCarteira ?? "");
  if (!alvo || /\bdebit/.test(alvo)) return null;

  const citado = escolherCartao(alvo, cartoes, { noCredito: false, parcelas: 1 });
  if (citado && citado !== PERGUNTAR_CARTAO) return citado;

  const maisEspecificos = cartoes.filter((c) => contemPalavra(normalize(c.nome), alvo));
  return maisEspecificos.length === 1 ? maisEspecificos[0] : null;
}

const JANELA_REPETICAO_MS = 30 * 1000;

/**
 * O iPhone nao manda um id da compra, entao "o mesmo aviso" e: mesma pessoa,
 * valor, loja e cartao em poucos segundos. Devolve o id da janela de 30s atual
 * (gravado no lancamento, em coluna unica) e o da anterior (so consultado,
 * pra pegar dois avisos que caem um de cada lado da virada). A janela e curta
 * de proposito: duas compras iguais de verdade precisam entrar.
 */
export function idsDaCaptura(
  compra: { userId: string; valor: number; loja: string | null; cartao: string | null },
  agora: Date,
): [atual: string, anterior: string] {
  const janela = Math.floor(agora.getTime() / JANELA_REPETICAO_MS);
  const id = (j: number) =>
    createHash("sha256")
      .update(JSON.stringify([compra.userId, compra.valor.toFixed(2), compra.loja, compra.cartao, j]))
      .digest("hex");
  return [id(janela), id(janela - 1)];
}
