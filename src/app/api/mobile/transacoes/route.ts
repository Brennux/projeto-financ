import { NextResponse } from "next/server";
import { getOptionalSession } from "@/lib/auth/dal";
import { mesDoParametro } from "@/lib/api/mes";
import { getTransacoesRecentes } from "@/lib/queries/transactions";

const LIMITE = 500;
const TAMANHO_MAXIMO_TERMO = 80;

/**
 * Extrato do mes pro app mobile, ja com autor e cartao:
 * GET /api/mobile/transacoes?mes=YYYY-MM&q=termo
 * (criar/editar/excluir usam as rotas de /api/transactions.)
 */
export async function GET(request: Request) {
  const session = await getOptionalSession();
  if (!session) {
    return NextResponse.json({ error: "Nao autenticado" }, { status: 401 });
  }

  const { searchParams } = new URL(request.url);
  const referenceDate = mesDoParametro(searchParams.get("mes"));
  const termo = (searchParams.get("q") ?? "").trim().slice(0, TAMANHO_MAXIMO_TERMO);

  try {
    return NextResponse.json(await getTransacoesRecentes(session.householdId, LIMITE, referenceDate, termo || undefined));
  } catch (err) {
    console.error(err);
    return NextResponse.json({ error: "Erro ao buscar transações" }, { status: 500 });
  }
}
