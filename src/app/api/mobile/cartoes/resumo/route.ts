import { NextResponse } from "next/server";
import { getOptionalSession } from "@/lib/auth/dal";
import { getResumoDosCartoes } from "@/lib/cartoes/server";
import { cartaoParaMobile, erro, naoAutenticado } from "@/lib/api/mobile";

/** Tela de cartoes: GET /api/mobile/cartoes/resumo (ativos e arquivados, como o site). */
export async function GET() {
  const session = await getOptionalSession();
  if (!session) return naoAutenticado();

  try {
    const cartoes = await getResumoDosCartoes(session.householdId, true);
    return NextResponse.json(cartoes.map(cartaoParaMobile));
  } catch (err) {
    console.error(err);
    return erro("Erro ao buscar cartões", 500);
  }
}
