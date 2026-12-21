import { getOptionalSession } from "@/lib/auth/dal";
import { erro, lerCorpo, naoAutenticado, respostaDaAcao } from "@/lib/api/mobile";
import { excluirCategoriaAction, salvarCategoria } from "@/app/actions/categorias";
import type { CategoriaInput } from "@/lib/validation/categoria";

type Params = { params: Promise<{ id: string }> };

/** Editar: PATCH /api/mobile/categorias/:id com a categoria inteira (mesmo corpo do POST). */
export async function PATCH(request: Request, { params }: Params) {
  const session = await getOptionalSession();
  if (!session) return naoAutenticado();

  const { id } = await params;
  const corpo = await lerCorpo(request);
  if (!corpo) return erro("Dados inválidos.");

  try {
    return respostaDaAcao(await salvarCategoria(id, corpo as unknown as CategoriaInput));
  } catch (err) {
    console.error(err);
    return erro("Erro ao salvar a categoria", 500);
  }
}

/** Excluir: as transacoes/recorrentes dela vao pra "Outros" e o orcamento dela some (regra do site). */
export async function DELETE(_request: Request, { params }: Params) {
  const session = await getOptionalSession();
  if (!session) return naoAutenticado();

  const { id } = await params;
  try {
    return respostaDaAcao(await excluirCategoriaAction(id));
  } catch (err) {
    console.error(err);
    return erro("Erro ao excluir a categoria", 500);
  }
}
