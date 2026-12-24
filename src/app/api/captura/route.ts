import { lerCorpo } from "@/lib/api/mobile";
import { donoDaChave, registrarCompraCapturada } from "@/lib/captura/server";

/**
 * Compra do Apple Pay: POST /api/captura, com a chave de /settings/apple-pay
 * em `Authorization: Bearer` e o corpo { valor, loja, cartao }.
 *
 * Quem chama e o app Atalhos do iPhone, e a resposta aparece numa notificacao.
 * Por isso e texto puro (inclusive nos erros), e nao { error } como no resto
 * da API: assim o atalho mostra a resposta sem precisar interpretar JSON.
 */
export async function POST(request: Request) {
  try {
    const dono = await donoDaChave(request.headers.get("authorization"));
    if (!dono) return texto("Chave do Financ inválida. Gere uma nova em Cartões > Apple Pay.", 401);

    const corpo = await lerCorpo(request);
    if (!corpo) return texto("O corpo do pedido precisa ser JSON com valor, loja e cartao.", 400);

    const { status, mensagem } = await registrarCompraCapturada(dono, corpo);
    return texto(mensagem, status);
  } catch (err) {
    console.error(err);
    return texto("O Financ não conseguiu lançar essa compra. Lance pelo app.", 500);
  }
}

function texto(mensagem: string, status: number) {
  return new Response(mensagem, { status, headers: { "Content-Type": "text/plain; charset=utf-8" } });
}
