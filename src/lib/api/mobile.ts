import { NextResponse } from "next/server";
import type { ResultadoAcao } from "@/app/actions/categorias";

/**
 * Pecas comuns das rotas /api/mobile: o app mostra o campo `error` ao
 * usuario, entao toda falha sai como { error: "mensagem" }.
 */

export function naoAutenticado() {
  return NextResponse.json({ error: "Nao autenticado" }, { status: 401 });
}

export function erro(mensagem: string, status = 400) {
  return NextResponse.json({ error: mensagem }, { status });
}

/**
 * Corpo JSON da requisicao se for um objeto; null se vier vazio, invalido
 * ou outro tipo (a rota responde "Dados inválidos."). Os campos em si sao
 * validados pelos schemas das acoes.
 */
export async function lerCorpo(request: Request): Promise<Record<string, unknown> | null> {
  const corpo: unknown = await request.json().catch(() => null);
  return typeof corpo === "object" && corpo !== null && !Array.isArray(corpo) ? (corpo as Record<string, unknown>) : null;
}

/** Resultado de uma server action -> { ok: true } (200/201) ou 400 { error }. */
export function respostaDaAcao(resultado: ResultadoAcao, statusOk = 200) {
  if (!resultado.ok) return erro(resultado.erro);
  return NextResponse.json({ ok: true }, { status: statusOk });
}

/** Le um booleano de um campo do corpo; undefined se ausente ou de outro tipo. */
export function campoBooleano(corpo: unknown, campo: string): boolean | undefined {
  if (typeof corpo !== "object" || corpo === null) return undefined;
  const valor = (corpo as Record<string, unknown>)[campo];
  return typeof valor === "boolean" ? valor : undefined;
}

/**
 * Origem publica de quem chamou (atras de proxy, a dos cabecalhos
 * x-forwarded-*), pra montar links que abrem no navegador.
 */
export function origemDaRequisicao(request: Request): string {
  const host = request.headers.get("x-forwarded-host")?.split(",")[0]?.trim();
  if (host) {
    const protocolo = request.headers.get("x-forwarded-proto")?.split(",")[0]?.trim() || "https";
    return `${protocolo}://${host}`;
  }
  return new URL(request.url).origin;
}

/** Link do convite como o site monta (origem de quem pediu + /invite/token). */
export function urlDoConvite(origem: string, token: string): string {
  return `${origem.replace(/\/+$/, "")}/invite/${token}`;
}

/** So os digitos do numero ("+55 94 93300-5887" -> "5594933005887"); null se nao houver. */
export function digitosDoNumero(numero: string | null | undefined): string | null {
  const digitos = numero?.replace(/\D/g, "") ?? "";
  return digitos || null;
}

/**
 * Link "clique pra conversar" do WhatsApp com o texto ja digitado (o mesmo
 * do site). O texto precisa ser SO o codigo -- o bot compara a mensagem inteira.
 */
export function linkWhatsApp(numeroBot: string, texto: string): string {
  return `https://wa.me/${numeroBot}?text=${encodeURIComponent(texto)}`;
}

const centavos = (v: number) => Math.round(v * 100) / 100;

/**
 * Resumo do cartao como o app recebe: o mesmo de getResumoDosCartoes mais
 * as duas contas que as paginas do site fazem na tela (limite disponivel e
 * o que ja esta comprometido em parcelas nas proximas faturas).
 */
export function cartaoParaMobile<T extends { limite: number | null; limiteUsado: number; proximas: { total: number }[] }>(
  cartao: T,
): T & { limiteDisponivel: number | null; comprometido: number } {
  return {
    ...cartao,
    limiteDisponivel: cartao.limite == null ? null : Math.max(0, centavos(cartao.limite - cartao.limiteUsado)),
    comprometido: centavos(cartao.proximas.reduce((soma, f) => soma + f.total, 0)),
  };
}

export interface TotalOrcamentos {
  limite: number;
  gasto: number;
  /** gasto / limite (0 quando nao ha limite). 1 = 100%. */
  percentual: number;
  /** null quando nao ha orcamento definido. */
  status: "good" | "warning" | "critical" | null;
}

/** Soma de todos os orcamentos do mes (o "velocimetro" do dashboard do site). */
export function totalDosOrcamentos(orcamentos: { limite: number; gasto: number }[]): TotalOrcamentos {
  const limite = centavos(orcamentos.reduce((soma, o) => soma + o.limite, 0));
  const gasto = centavos(orcamentos.reduce((soma, o) => soma + o.gasto, 0));
  if (limite <= 0) return { limite, gasto, percentual: 0, status: null };
  const percentual = gasto / limite;
  return {
    limite,
    gasto,
    percentual,
    status: percentual >= 1 ? "critical" : percentual >= 0.8 ? "warning" : "good",
  };
}
