import { getOptionalSession } from "@/lib/auth/dal";
import { erro, lerCorpo, naoAutenticado, respostaDaAcao } from "@/lib/api/mobile";
import { excluirRecorrencia, salvarRecorrencia } from "@/app/actions/recorrencias";
import type { RecorrenciaInput } from "@/lib/validation/recorrencia";

type Params = { params: Promise<{ id: string }> };

/** Editar: PATCH /api/mobile/recorrentes/:id com o recorrente inteiro (mesmo corpo do POST). */
export async function PATCH(request: Request, { params }: Params) {
  const session = await getOptionalSession();
  if (!session) return naoAutenticado();

  const { id } = await params;
  const corpo = await lerCorpo(request);
  if (!corpo) return erro("Dados inválidos.");

  try {
    return respostaDaAcao(await salvarRecorrencia(id, corpo as unknown as RecorrenciaInput));
  } catch (err) {
    console.error(err);
    return erro("Erro ao salvar o lançamento recorrente", 500);
  }
}

/** Excluir: os lancamentos ja gerados continuam no extrato. */
export async function DELETE(_request: Request, { params }: Params) {
  const session = await getOptionalSession();
  if (!session) return naoAutenticado();

  const { id } = await params;
  try {
    return respostaDaAcao(await excluirRecorrencia(id));
  } catch (err) {
    console.error(err);
    return erro("Erro ao excluir o lançamento recorrente", 500);
  }
}
