import { NextResponse } from "next/server";
import { getOptionalSession } from "@/lib/auth/dal";
import { erro, naoAutenticado, origemDaRequisicao, urlDoConvite } from "@/lib/api/mobile";
import { createInvite } from "@/app/actions/household";

/**
 * Novo convite: POST /api/mobile/household/convites. O link usa a origem
 * de quem pediu (o mesmo servidor que o app usa), como o site faz com
 * window.location.origin. Expira em 7 dias ou no primeiro uso.
 */
export async function POST(request: Request) {
  const session = await getOptionalSession();
  if (!session) return naoAutenticado();

  try {
    const { token, expiraEm } = await createInvite();
    return NextResponse.json({ token, url: urlDoConvite(origemDaRequisicao(request), token), expiraEm }, { status: 201 });
  } catch (err) {
    console.error(err);
    return erro("Erro ao gerar o convite", 500);
  }
}
