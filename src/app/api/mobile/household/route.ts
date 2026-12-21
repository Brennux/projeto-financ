import { NextResponse } from "next/server";
import prisma from "@/lib/prisma";
import { getOptionalSession } from "@/lib/auth/dal";
import { erro, naoAutenticado } from "@/lib/api/mobile";

/** Household e membros: GET /api/mobile/household */
export async function GET() {
  const session = await getOptionalSession();
  if (!session) return naoAutenticado();

  try {
    const household = await prisma.household.findUnique({
      where: { id: session.householdId },
      include: { users: { select: { id: true, nome: true, email: true }, orderBy: { criadoEm: "asc" } } },
    });
    if (!household) return erro("Household não encontrado", 404);

    return NextResponse.json({
      id: household.id,
      nome: household.name,
      membros: household.users.map((u) => ({ ...u, voce: u.id === session.userId })),
    });
  } catch (err) {
    console.error(err);
    return erro("Erro ao carregar o household", 500);
  }
}
