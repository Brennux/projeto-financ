import { NextResponse } from "next/server";
import { getOptionalSession } from "@/lib/auth/dal";
import { getCartoes } from "@/lib/cartoes/server";

/** Cartoes ativos do household (pra escolher no formulario do app mobile). */
export async function GET() {
  const session = await getOptionalSession();
  if (!session) {
    return NextResponse.json({ error: "Nao autenticado" }, { status: 401 });
  }

  try {
    return NextResponse.json(await getCartoes(session.householdId));
  } catch (err) {
    console.error(err);
    return NextResponse.json({ error: "Erro ao buscar cartões" }, { status: 500 });
  }
}
