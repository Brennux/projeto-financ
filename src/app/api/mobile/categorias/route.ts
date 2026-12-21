import { NextResponse } from "next/server";
import prisma from "@/lib/prisma";
import { getOptionalSession } from "@/lib/auth/dal";
import { getCategorias } from "@/lib/categorias/server";
import { erro, lerCorpo, naoAutenticado, respostaDaAcao } from "@/lib/api/mobile";
import { salvarCategoria } from "@/app/actions/categorias";
import type { CategoriaInput } from "@/lib/validation/categoria";

/**
 * Categorias do household (formulario, cores/icones e a tela de gerenciar
 * no app mobile). `uso` = quantas transacoes usam a categoria.
 */
export async function GET() {
  const session = await getOptionalSession();
  if (!session) {
    return NextResponse.json({ error: "Nao autenticado" }, { status: 401 });
  }

  try {
    const [categorias, contagem] = await Promise.all([
      getCategorias(session.householdId),
      prisma.transaction.groupBy({
        by: ["categoria"],
        where: { householdId: session.householdId },
        _count: { _all: true },
      }),
    ]);
    const uso = new Map(contagem.map((c) => [c.categoria, c._count._all]));
    return NextResponse.json(
      categorias.map(({ id, nome, tipos, cor, icone, sistema, palavrasChave }) => ({
        id,
        nome,
        tipos,
        cor,
        icone,
        sistema,
        palavrasChave,
        uso: uso.get(nome) ?? 0,
      })),
    );
  } catch (err) {
    console.error(err);
    return NextResponse.json({ error: "Erro ao buscar categorias" }, { status: 500 });
  }
}

/** Nova categoria: POST /api/mobile/categorias { nome, tipos, cor, icone, palavrasChave } */
export async function POST(request: Request) {
  const session = await getOptionalSession();
  if (!session) return naoAutenticado();

  const corpo = await lerCorpo(request);
  if (!corpo) return erro("Dados inválidos.");

  try {
    return respostaDaAcao(await salvarCategoria(null, corpo as unknown as CategoriaInput), 201);
  } catch (err) {
    console.error(err);
    return erro("Erro ao salvar a categoria", 500);
  }
}
