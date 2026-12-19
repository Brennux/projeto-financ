import "server-only";
import { SignJWT, jwtVerify } from "jose";
import { cookies } from "next/headers";

const SESSION_COOKIE = "session";
// Sessao vale 24h a partir do login -- depois disso precisa entrar de novo.
// Fonte unica pro "exp" do JWT, pro maxTokenAge da verificacao e pro cookie.
export const SESSION_DURATION_SECONDS = 24 * 60 * 60;

const secretKey = process.env.SESSION_SECRET;
if (!secretKey) {
  throw new Error("SESSION_SECRET nao configurada. Veja .env.example.");
}
const encodedKey = new TextEncoder().encode(secretKey);

export interface SessionPayload {
  userId: string;
  householdId: string;
  expiresAt: number;
  [key: string]: unknown;
}

export async function encrypt(payload: SessionPayload): Promise<string> {
  return new SignJWT(payload)
    .setProtectedHeader({ alg: "HS256" })
    .setIssuedAt()
    .setExpirationTime(`${SESSION_DURATION_SECONDS}s`)
    .sign(encodedKey);
}

export async function decrypt(session: string | undefined): Promise<SessionPayload | undefined> {
  if (!session) return undefined;
  try {
    // maxTokenAge confere o "iat": derruba tambem tokens antigos emitidos com
    // validade maior (ex.: os de 30 dias de antes dessa mudanca).
    const { payload } = await jwtVerify(session, encodedKey, {
      algorithms: ["HS256"],
      maxTokenAge: SESSION_DURATION_SECONDS,
    });
    return payload as SessionPayload;
  } catch {
    return undefined;
  }
}

/**
 * Mesmo JWT do cookie, entregue direto pra quem nao tem navegador (o app
 * mobile manda de volta em `Authorization: Bearer <token>`). Mesma validade
 * de 24h -- um token vazado vale tanto quanto um cookie vazado.
 */
export async function emitirToken(userId: string, householdId: string): Promise<{ token: string; expiresAt: Date }> {
  const expiresAt = new Date(Date.now() + SESSION_DURATION_SECONDS * 1000);
  const token = await encrypt({ userId, householdId, expiresAt: expiresAt.getTime() });
  return { token, expiresAt };
}

/** Extrai o token de um cabecalho `Authorization: Bearer <token>`; undefined se nao for esse formato. */
export function tokenDoCabecalho(authorization: string | null | undefined): string | undefined {
  const match = authorization?.match(/^Bearer\s+(\S+)\s*$/i);
  return match?.[1];
}

export async function createSession(userId: string, householdId: string): Promise<void> {
  const { token: session, expiresAt } = await emitirToken(userId, householdId);
  const cookieStore = await cookies();

  cookieStore.set(SESSION_COOKIE, session, {
    httpOnly: true,
    secure: process.env.NODE_ENV === "production",
    expires: expiresAt,
    sameSite: "lax",
    path: "/",
  });
}

export async function deleteSession(): Promise<void> {
  const cookieStore = await cookies();
  cookieStore.delete(SESSION_COOKIE);
}
