import { getOptionalSession } from "@/lib/auth/dal";
import { campoBooleano, erro, lerCorpo, naoAutenticado, respostaDaAcao } from "@/lib/api/mobile";
import { alternarRecorrencia } from "@/app/actions/recorrencias";

/**
 * Ativar/pausar: POST /api/mobile/recorrentes/:id/ativo { ativo: boolean }.
 * Reativar recomeca da proxima data (nao cobra os meses pausados).
 */
export async function POST(request: Request, { params }: { params: Promise<{ id: string }> }) {
  const session = await getOptionalSession();
  if (!session) return naoAutenticado();

  const { id } = await params;
  const ativo = campoBooleano(await lerCorpo(request), "ativo");
  if (ativo === undefined) return erro("Informe se o lançamento fica ativo (true) ou pausado (false).");

  try {
    return respostaDaAcao(await alternarRecorrencia(id, ativo));
  } catch (err) {
    console.error(err);
    return erro("Erro ao atualizar o lançamento recorrente", 500);
  }
}
