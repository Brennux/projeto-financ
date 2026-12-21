import { getOptionalSession } from "@/lib/auth/dal";
import { campoBooleano, erro, lerCorpo, naoAutenticado, respostaDaAcao } from "@/lib/api/mobile";
import { marcarFaturaPaga } from "@/app/actions/cartoes";

/**
 * Marcar/desmarcar fatura paga: POST /api/mobile/cartoes/:id/fatura-paga
 * { mes: "YYYY-MM" (mes do vencimento), paga: boolean }. Nao cria despesa:
 * so libera o limite e muda o status.
 */
export async function POST(request: Request, { params }: { params: Promise<{ id: string }> }) {
  const session = await getOptionalSession();
  if (!session) return naoAutenticado();

  const { id } = await params;
  const corpo = await lerCorpo(request);
  const paga = campoBooleano(corpo, "paga");
  const mes = corpo?.mes;
  if (paga === undefined || typeof mes !== "string") return erro("Informe a fatura (mes) e se está paga.");

  try {
    return respostaDaAcao(await marcarFaturaPaga(id, mes, paga));
  } catch (err) {
    console.error(err);
    return erro("Erro ao atualizar a fatura", 500);
  }
}
