import "server-only";
import { cache } from "react";
import { cookies, headers } from "next/headers";
import { redirect } from "next/navigation";
import { decrypt, tokenDoCabecalho, type SessionPayload } from "./session";

/**
 * Navegador manda o cookie; o app mobile manda `Authorization: Bearer`.
 * Os dois carregam o mesmo JWT, entao toda rota de API escopada por
 * getOptionalSession() serve as duas origens sem codigo a mais. Se veio
 * Bearer, ele decide sozinho (token invalido = nao autenticado, sem cair
 * pro cookie).
 */
async function readSession(): Promise<SessionPayload | undefined> {
  const bearer = tokenDoCabecalho((await headers()).get("authorization"));
  if (bearer) return decrypt(bearer);
  const cookieStore = await cookies();
  return decrypt(cookieStore.get("session")?.value);
}

/**
 * Para uso em paginas/rotas que exigem autenticacao -- redireciona pra
 * /login se a sessao nao existir ou for invalida.
 */
export const verifySession = cache(async (): Promise<SessionPayload> => {
  const session = await readSession();
  if (!session?.userId) {
    redirect("/login");
  }
  return session;
});

/**
 * Para uso em paginas publicas que precisam se comportar diferente quando
 * ja existe uma sessao (ex.: /invite/[token]) -- nunca redireciona.
 */
export const getOptionalSession = cache(async (): Promise<SessionPayload | undefined> => {
  return readSession();
});
