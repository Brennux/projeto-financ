import { describe, expect, it } from "vitest";
import type { Prisma } from "@/generated/prisma";
import { isLinkCodeClaimable, vinculosDaMesmaPessoa } from "../linkCode";
import { identitiesOverlap, type IncomingIdentity } from "../phone";

interface ContaFake {
  id: string;
  whatsAppJid: string | null;
  whatsAppJidAlt: string | null;
}

/** Avalia o where de vinculosDaMesmaPessoa como o Postgres faria (NULL nunca entra no IN). */
function bateNoBanco(where: Prisma.UserWhereInput, conta: ContaFake): boolean {
  const excetoId = (where.id as { not: string }).not;
  const condicoes = where.OR as Array<{ whatsAppJid?: { in: string[] }; whatsAppJidAlt?: { in: string[] } }>;
  return (
    conta.id !== excetoId &&
    condicoes.some((c) =>
      c.whatsAppJid
        ? conta.whatsAppJid !== null && c.whatsAppJid.in.includes(conta.whatsAppJid)
        : conta.whatsAppJidAlt !== null && c.whatsAppJidAlt!.in.includes(conta.whatsAppJidAlt),
    )
  );
}

describe("vinculosDaMesmaPessoa", () => {
  const LID = "32577326948544@lid";
  const PN = "559981130945@s.whatsapp.net";
  const OUTRO_LID = "11111111111111@lid";
  const OUTRO_PN = "5594999990000@s.whatsapp.net";
  const formas = [LID, PN, OUTRO_LID, OUTRO_PN];
  const formasOuNull = [...formas, null];

  it("acha a conta antiga pelo mesmo criterio que o bot usa pra identificar o remetente", () => {
    // Todas as combinacoes de mensagem recebida x conta vinculada: o banco
    // tem que desvincular exatamente as contas que o bot reconheceria como
    // dona da mensagem (findUserByIncomingJid -> identitiesOverlap).
    for (const jid of formas) {
      for (const jidAlt of formasOuNull) {
        const identity: IncomingIdentity = { jid, jidAlt };
        const where = vinculosDaMesmaPessoa(identity, "conta-nova");
        for (const contaJid of formas) {
          for (const contaJidAlt of formasOuNull) {
            const conta = { id: "conta-antiga", whatsAppJid: contaJid, whatsAppJidAlt: contaJidAlt };
            const botReconhece = identitiesOverlap(identity, { jid: contaJid, jidAlt: contaJidAlt });
            expect(bateNoBanco(where, conta), JSON.stringify({ identity, conta })).toBe(botReconhece);
          }
        }
      }
    }
  });

  it("acha a conta vinculada so pela forma alternativa do numero", () => {
    // Conta antiga vinculada pelo numero (PN); mensagem nova chega pelo LID.
    const where = vinculosDaMesmaPessoa({ jid: LID, jidAlt: PN }, "conta-nova");
    expect(bateNoBanco(where, { id: "conta-antiga", whatsAppJid: PN, whatsAppJidAlt: null })).toBe(true);
  });

  it("nunca desvincula a propria conta que esta recebendo o numero", () => {
    const where = vinculosDaMesmaPessoa({ jid: LID, jidAlt: PN }, "conta-nova");
    expect(bateNoBanco(where, { id: "conta-nova", whatsAppJid: LID, whatsAppJidAlt: PN })).toBe(false);
  });

  it("nao mexe em conta de outra pessoa", () => {
    const where = vinculosDaMesmaPessoa({ jid: LID, jidAlt: PN }, "conta-nova");
    expect(bateNoBanco(where, { id: "esposa", whatsAppJid: OUTRO_LID, whatsAppJidAlt: OUTRO_PN })).toBe(false);
  });
});

describe("isLinkCodeClaimable", () => {
  const AGORA = new Date("2026-09-28T12:00:00Z");

  it("aceita codigo valido, nao expirado e nao usado", () => {
    const linkCode = { expiraEm: new Date("2026-09-28T12:10:00Z"), usadoEm: null };
    expect(isLinkCodeClaimable(linkCode, AGORA)).toBe(true);
  });

  it("rejeita codigo expirado", () => {
    const linkCode = { expiraEm: new Date("2026-09-28T11:00:00Z"), usadoEm: null };
    expect(isLinkCodeClaimable(linkCode, AGORA)).toBe(false);
  });

  it("rejeita codigo ja utilizado", () => {
    const linkCode = { expiraEm: new Date("2026-09-28T12:10:00Z"), usadoEm: new Date("2026-09-28T11:55:00Z") };
    expect(isLinkCodeClaimable(linkCode, AGORA)).toBe(false);
  });
});
