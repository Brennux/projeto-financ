import { NextResponse } from "next/server";
import { getOptionalSession } from "@/lib/auth/dal";
import { getCartoes } from "@/lib/cartoes/server";
import { erro, lerCorpo, naoAutenticado, respostaDaAcao } from "@/lib/api/mobile";
import { salvarCartao } from "@/app/actions/cartoes";
import type { CartaoInput } from "@/lib/validation/cartao";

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

/** Novo cartao: POST /api/mobile/cartoes { nome, cor, limite, diaFechamento, diaVencimento } */
export async function POST(request: Request) {
  const session = await getOptionalSession();
  if (!session) return naoAutenticado();

  const corpo = await lerCorpo(request);
  if (!corpo) return erro("Dados inválidos.");

  try {
    return respostaDaAcao(await salvarCartao(null, corpo as unknown as CartaoInput), 201);
  } catch (err) {
    console.error(err);
    return erro("Erro ao salvar o cartão", 500);
  }
}
