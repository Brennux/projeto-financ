import { NextResponse } from "next/server";
import prisma from "@/lib/prisma";
import { getOptionalSession } from "@/lib/auth/dal";
import { materializarRecorrencias } from "@/lib/recorrencias/server";
import { erro, lerCorpo, naoAutenticado, respostaDaAcao } from "@/lib/api/mobile";
import { salvarRecorrencia } from "@/app/actions/recorrencias";
import type { RecorrenciaInput } from "@/lib/validation/recorrencia";

/** Lancamentos recorrentes: GET /api/mobile/recorrentes (ativos primeiro, por dia do mes). */
export async function GET() {
  const session = await getOptionalSession();
  if (!session) return naoAutenticado();

  try {
    await materializarRecorrencias(session.householdId);
    const linhas = await prisma.recurringTransaction.findMany({
      where: { householdId: session.householdId },
      include: { user: { select: { nome: true } } },
      orderBy: [{ ativo: "desc" }, { diaDoMes: "asc" }, { descricao: "asc" }],
    });

    return NextResponse.json(
      linhas.map((r) => ({
        id: r.id,
        tipo: r.tipo,
        valor: Number(r.valor),
        categoria: r.categoria,
        descricao: r.descricao,
        diaDoMes: r.diaDoMes,
        proximaData: r.proximaData,
        ativo: r.ativo,
        autor: r.user?.nome ?? null,
      })),
    );
  } catch (err) {
    console.error(err);
    return erro("Erro ao buscar lançamentos recorrentes", 500);
  }
}

/** Novo: POST /api/mobile/recorrentes { tipo, valor, categoria, descricao, diaDoMes } */
export async function POST(request: Request) {
  const session = await getOptionalSession();
  if (!session) return naoAutenticado();

  const corpo = await lerCorpo(request);
  if (!corpo) return erro("Dados inválidos.");

  try {
    return respostaDaAcao(await salvarRecorrencia(null, corpo as unknown as RecorrenciaInput), 201);
  } catch (err) {
    console.error(err);
    return erro("Erro ao salvar o lançamento recorrente", 500);
  }
}
