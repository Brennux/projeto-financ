"use server";

import { verifySession } from "@/lib/auth/dal";
import { gerarChave, revogarChave, type StatusDaChave } from "@/lib/captura/server";

export async function gerarMinhaChaveDeCaptura(): Promise<{ chave: string; status: StatusDaChave }> {
  const session = await verifySession();
  return gerarChave(session.userId);
}

export async function revogarMinhaChaveDeCaptura(): Promise<void> {
  const session = await verifySession();
  await revogarChave(session.userId);
}
