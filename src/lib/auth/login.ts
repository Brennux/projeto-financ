import "server-only";
import prisma from "@/lib/prisma";
import { verifyPassword, DUMMY_HASH } from "./password";
import { iniciarTentativa } from "./tentativas";
import { mensagemBloqueio } from "./limite-tentativas";

export type ResultadoLogin =
  | { ok: true; usuario: { id: string; nome: string; email: string; householdId: string } }
  | { ok: false; motivo: "bloqueado" | "credenciais"; error: string };

/**
 * Confere email+senha respeitando o limite de tentativas. Usado pelo login
 * do site (Server Action, que grava o cookie) e pelo do app mobile (rota de
 * API, que devolve o token) -- a regra mora num lugar so.
 */
export async function autenticar(email: string, password: string): Promise<ResultadoLogin> {
  // Checa o limite antes de olhar a senha: bloqueado nao testa nada, entao
  // nao da pra continuar adivinhando durante o bloqueio. Vale igual pra email
  // que nao existe, pra o bloqueio nao revelar quais contas existem.
  const tentativa = await iniciarTentativa("login", email);
  if (tentativa.bloqueadaAte) {
    return { ok: false, motivo: "bloqueado", error: mensagemBloqueio(tentativa.bloqueadaAte) };
  }

  const user = await prisma.user.findUnique({ where: { email } });
  // Compara sempre, mesmo se o usuario nao existir, pra login com email
  // inexistente levar o mesmo tempo de senha errada (evita enumerar contas).
  const senhaOk = await verifyPassword(password, user?.senhaHash ?? DUMMY_HASH);

  if (!user || !senhaOk) {
    return { ok: false, motivo: "credenciais", error: "Email ou senha invalidos." };
  }

  await tentativa.registrarSucesso();
  return {
    ok: true,
    usuario: { id: user.id, nome: user.nome, email: user.email, householdId: user.householdId },
  };
}
