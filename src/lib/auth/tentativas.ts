import "server-only";
import { after } from "next/server";
import { headers } from "next/headers";
import prisma from "@/lib/prisma";
import type { AuthAttemptTipo } from "@/generated/prisma";
import { LIMITES, RETENCAO_MS, bloqueioMaisLongo, errosSeguidos, fimDoBloqueio } from "./limite-tentativas";

export interface Tentativa {
  /** Quando o bloqueio termina; null = pode seguir. */
  bloqueadaAte: Date | null;
  /** Chamar quando o login/cadastro der certo. */
  registrarSucesso: () => Promise<void>;
}

/**
 * Registra a tentativa ANTES de contar as anteriores (e antes de testar a
 * senha). A ordem importa: se contasse primeiro e gravasse depois, um
 * atacante disparando 100 requisicoes simultaneas passaria com todas antes
 * de qualquer uma ser gravada. Gravando primeiro, no maximo `maximo` delas
 * chegam a testar a senha dentro da janela.
 *
 * Tentativa bloqueada e apagada: ela nem testou senha, entao nao deve
 * estender o bloqueio de quem so esta esperando, nem encher a tabela durante
 * um ataque.
 */
export async function iniciarTentativa(tipo: AuthAttemptTipo, email: string): Promise<Tentativa> {
  const ip = await ipDoCliente();
  const { id } = await prisma.authAttempt.create({ data: { tipo, email, ip }, select: { id: true } });

  const bloqueadaAte = tipo === "login" ? await bloqueioLogin(id, email, ip) : await bloqueioSignup(id, ip);

  if (bloqueadaAte) {
    await prisma.authAttempt.delete({ where: { id } });
  }

  return {
    bloqueadaAte,
    registrarSucesso: async () => {
      await prisma.authAttempt.update({ where: { id }, data: { sucesso: true } });
      // Limpa o historico antigo depois que a resposta sai, sem atrasar o login.
      after(() => prisma.authAttempt.deleteMany({ where: { criadoEm: { lt: desde(RETENCAO_MS) } } }));
    },
  };
}

async function bloqueioLogin(idAtual: string, email: string, ip: string): Promise<Date | null> {
  const [porEmailIp, porIp] = await Promise.all([
    prisma.authAttempt.findMany({
      where: {
        tipo: "login",
        email,
        ip,
        id: { not: idAtual },
        criadoEm: { gte: desde(LIMITES.loginEmailIp.janelaMs) },
      },
      orderBy: { criadoEm: "desc" },
      take: LIMITES.loginEmailIp.maximo,
      select: { sucesso: true, criadoEm: true },
    }),
    prisma.authAttempt.findMany({
      where: {
        tipo: "login",
        ip,
        sucesso: false,
        id: { not: idAtual },
        criadoEm: { gte: desde(LIMITES.loginIp.janelaMs) },
      },
      orderBy: { criadoEm: "desc" },
      take: LIMITES.loginIp.maximo,
      select: { criadoEm: true },
    }),
  ]);

  return bloqueioMaisLongo(
    fimDoBloqueio(errosSeguidos(porEmailIp), LIMITES.loginEmailIp),
    fimDoBloqueio(
      porIp.map((t) => t.criadoEm),
      LIMITES.loginIp,
    ),
  );
}

async function bloqueioSignup(idAtual: string, ip: string): Promise<Date | null> {
  const recentes = await prisma.authAttempt.findMany({
    where: { tipo: "signup", ip, id: { not: idAtual }, criadoEm: { gte: desde(LIMITES.signupIp.janelaMs) } },
    orderBy: { criadoEm: "desc" },
    take: LIMITES.signupIp.maximo,
    select: { criadoEm: true },
  });

  return fimDoBloqueio(
    recentes.map((t) => t.criadoEm),
    LIMITES.signupIp,
  );
}

/**
 * IP de quem fez a requisicao. Na Vercel o x-forwarded-for e reescrito pela
 * propria plataforma (o cliente nao consegue forjar) e o primeiro valor e o
 * IP real. Em dev local pode nao vir nada -- ai todo mundo cai no mesmo
 * "desconhecido", o que so importa em dev.
 */
async function ipDoCliente(): Promise<string> {
  const h = await headers();
  const ip = h.get("x-forwarded-for")?.split(",")[0]?.trim() || h.get("x-real-ip")?.trim();
  return (ip || "desconhecido").slice(0, 64);
}

function desde(ms: number): Date {
  return new Date(Date.now() - ms);
}
