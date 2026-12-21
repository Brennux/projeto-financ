import { getOptionalSession } from "@/lib/auth/dal";
import { campoBooleano, erro, lerCorpo, naoAutenticado, respostaDaAcao } from "@/lib/api/mobile";
import { arquivarCartao } from "@/app/actions/cartoes";

/** Arquivar/desarquivar: POST /api/mobile/cartoes/:id/arquivar { arquivar: boolean } */
export async function POST(request: Request, { params }: { params: Promise<{ id: string }> }) {
  const session = await getOptionalSession();
  if (!session) return naoAutenticado();

  const { id } = await params;
  const arquivar = campoBooleano(await lerCorpo(request), "arquivar");
  if (arquivar === undefined) return erro("Informe se é pra arquivar (true) ou desarquivar (false).");

  try {
    return respostaDaAcao(await arquivarCartao(id, arquivar));
  } catch (err) {
    console.error(err);
    return erro("Erro ao arquivar o cartão", 500);
  }
}
