import { NextResponse } from "next/server";
import prisma from "@/lib/prisma";
import { getOptionalSession } from "@/lib/auth/dal";
import { erro, naoAutenticado } from "@/lib/api/mobile";

/** Perfil pro topo do app: GET /api/mobile/me */
export async function GET() {
  const session = await getOptionalSession();
  if (!session) return naoAutenticado();

  try {
    const usuario = await prisma.user.findUnique({
      where: { id: session.userId },
      select: { id: true, nome: true, email: true, household: { select: { id: true, name: true } } },
    });
    if (!usuario) return erro("Usuário não encontrado", 401);

    return NextResponse.json({
      usuario: { id: usuario.id, nome: usuario.nome, email: usuario.email },
      household: { id: usuario.household.id, nome: usuario.household.name },
    });
  } catch (err) {
    console.error(err);
    return erro("Erro ao carregar o perfil", 500);
  }
}
