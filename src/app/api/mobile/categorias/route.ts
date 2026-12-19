import { NextResponse } from "next/server";
import { getOptionalSession } from "@/lib/auth/dal";
import { getCategorias } from "@/lib/categorias/server";

/** Categorias do household (pro formulario e pras cores/icones no app mobile). */
export async function GET() {
  const session = await getOptionalSession();
  if (!session) {
    return NextResponse.json({ error: "Nao autenticado" }, { status: 401 });
  }

  try {
    const categorias = await getCategorias(session.householdId);
    return NextResponse.json(categorias.map(({ id, nome, tipos, cor, icone, sistema }) => ({ id, nome, tipos, cor, icone, sistema })));
  } catch (err) {
    console.error(err);
    return NextResponse.json({ error: "Erro ao buscar categorias" }, { status: 500 });
  }
}
