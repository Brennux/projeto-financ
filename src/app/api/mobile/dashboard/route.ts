import { NextResponse } from "next/server";
import { subMonths } from "date-fns";
import prisma from "@/lib/prisma";
import { getOptionalSession } from "@/lib/auth/dal";
import { mesDoParametro } from "@/lib/api/mes";
import { getOrcamentosComGasto } from "@/lib/queries/budgets";
import { materializarRecorrencias } from "@/lib/recorrencias/server";
import {
  getDespesasPorCategoria,
  getResumoMensal,
  getTendenciaMensal,
  getTransacoesRecentes,
} from "@/lib/queries/transactions";

/** Tela inicial do app mobile: GET /api/mobile/dashboard?mes=YYYY-MM */
export async function GET(request: Request) {
  const session = await getOptionalSession();
  if (!session) {
    return NextResponse.json({ error: "Nao autenticado" }, { status: 401 });
  }

  const referenceDate = mesDoParametro(new URL(request.url).searchParams.get("mes"));

  try {
    // Lancamentos recorrentes que venceram entram antes das consultas (igual ao site).
    await materializarRecorrencias(session.householdId);

    const [usuario, resumo, resumoAnterior, despesasPorCategoria, orcamentos, tendencia, recentes] = await Promise.all([
      prisma.user.findUnique({ where: { id: session.userId }, select: { nome: true } }),
      getResumoMensal(session.householdId, referenceDate),
      getResumoMensal(session.householdId, subMonths(referenceDate, 1)),
      getDespesasPorCategoria(session.householdId, referenceDate),
      getOrcamentosComGasto(session.householdId, referenceDate),
      getTendenciaMensal(session.householdId, referenceDate),
      getTransacoesRecentes(session.householdId, 8, referenceDate),
    ]);

    return NextResponse.json({
      usuario: { nome: usuario?.nome ?? "" },
      resumo,
      saldoAnterior: resumoAnterior.saldo,
      despesasPorCategoria,
      orcamentos,
      tendencia,
      recentes,
    });
  } catch (err) {
    console.error(err);
    return NextResponse.json({ error: "Erro ao carregar o painel" }, { status: 500 });
  }
}
