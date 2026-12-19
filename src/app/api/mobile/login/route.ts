import { NextResponse } from "next/server";
import { loginSchema } from "@/lib/validation/auth";
import { autenticar } from "@/lib/auth/login";
import { emitirToken } from "@/lib/auth/session";

/**
 * Login do app mobile: em vez de gravar cookie, devolve o JWT pra o app
 * guardar e mandar em `Authorization: Bearer <token>` nas outras rotas.
 */
export async function POST(request: Request) {
  const body = await request.json().catch(() => null);
  const parsed = loginSchema.safeParse(body);
  if (!parsed.success) {
    return NextResponse.json(
      { error: "Dados inválidos", detalhes: parsed.error.flatten() },
      { status: 400 },
    );
  }

  const resultado = await autenticar(parsed.data.email, parsed.data.password);
  if (!resultado.ok) {
    return NextResponse.json({ error: resultado.error }, { status: resultado.motivo === "bloqueado" ? 429 : 401 });
  }

  const { id, nome, email, householdId } = resultado.usuario;
  const { token, expiresAt } = await emitirToken(id, householdId);
  return NextResponse.json({ token, expiraEm: expiresAt, usuario: { id, nome, email } });
}
