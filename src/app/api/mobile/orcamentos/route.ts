import { NextResponse } from "next/server";
import { getOptionalSession } from "@/lib/auth/dal";
import { mesDoParametro } from "@/lib/api/mes";
import { erro, naoAutenticado, totalDosOrcamentos } from "@/lib/api/mobile";
import { getCategorias } from "@/lib/categorias/server";
import { getOrcamentosComGasto } from "@/lib/queries/budgets";

/**
 * Tela de orcamentos: GET /api/mobile/orcamentos?mes=YYYY-MM (padrao: mes atual).
 * Criar/editar/excluir usam /api/budgets e /api/budgets/:id.
 */
export async function GET(request: Request) {
  const session = await getOptionalSession();
  if (!session) return naoAutenticado();

  const referenceDate = mesDoParametro(new URL(request.url).searchParams.get("mes"));

  try {
    const [orcamentos, categorias] = await Promise.all([
      getOrcamentosComGasto(session.householdId, referenceDate),
      getCategorias(session.householdId),
    ]);
    // Orcamento so pra categoria que aceita despesa (Salario, por ex., nao entra).
    const categoriasSemOrcamento = categorias
      .filter((c) => c.tipos.includes("despesa") && !orcamentos.some((o) => o.categoria === c.nome))
      .map((c) => c.nome);

    return NextResponse.json({ orcamentos, total: totalDosOrcamentos(orcamentos), categoriasSemOrcamento });
  } catch (err) {
    console.error(err);
    return erro("Erro ao buscar orçamentos", 500);
  }
}
