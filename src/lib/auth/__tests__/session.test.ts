import { describe, expect, it } from "vitest";
import { SignJWT, decodeJwt } from "jose";
import { encrypt, decrypt, emitirToken, tokenDoCabecalho, SESSION_DURATION_SECONDS } from "../session";

describe("tokenDoCabecalho", () => {
  it("extrai o token de 'Bearer <token>'", () => {
    expect(tokenDoCabecalho("Bearer abc.def.ghi")).toBe("abc.def.ghi");
    expect(tokenDoCabecalho("bearer   abc.def.ghi ")).toBe("abc.def.ghi");
  });

  it("ignora cabecalho ausente ou em outro formato", () => {
    expect(tokenDoCabecalho(null)).toBeUndefined();
    expect(tokenDoCabecalho("")).toBeUndefined();
    expect(tokenDoCabecalho("Bearer")).toBeUndefined();
    expect(tokenDoCabecalho("Basic dXNlcjpzZW5oYQ==")).toBeUndefined();
    expect(tokenDoCabecalho("Bearer a b")).toBeUndefined();
  });
});

describe("emitirToken", () => {
  it("emite um token que o decrypt aceita, com a mesma validade do cookie", async () => {
    const antes = Date.now();
    const { token, expiresAt } = await emitirToken("user_1", "house_1");
    const decoded = await decrypt(token);

    expect(decoded?.userId).toBe("user_1");
    expect(decoded?.householdId).toBe("house_1");
    expect(expiresAt.getTime() - antes).toBeGreaterThanOrEqual(SESSION_DURATION_SECONDS * 1000);
  });
});

const encodedKey = new TextEncoder().encode(process.env.SESSION_SECRET);

describe("encrypt/decrypt", () => {
  it("faz o round-trip do payload da sessao", async () => {
    const payload = { userId: "user_1", householdId: "house_1", expiresAt: Date.now() + 1000 };
    const token = await encrypt(payload);
    const decoded = await decrypt(token);

    expect(decoded?.userId).toBe(payload.userId);
    expect(decoded?.householdId).toBe(payload.householdId);
  });

  it("retorna undefined pra token adulterado", async () => {
    const token = await encrypt({ userId: "user_1", householdId: "house_1", expiresAt: Date.now() + 1000 });

    expect(await decrypt(`${token}adulterado`)).toBeUndefined();
  });

  it("emite token valido por 24 horas", async () => {
    const token = await encrypt({ userId: "user_1", householdId: "house_1", expiresAt: Date.now() + 1000 });
    const { exp, iat } = decodeJwt(token);

    expect(SESSION_DURATION_SECONDS).toBe(24 * 60 * 60);
    expect(exp! - iat!).toBe(SESSION_DURATION_SECONDS);
  });

  it("rejeita token emitido ha mais de 24h mesmo com exp no futuro", async () => {
    // Simula um token antigo de 30 dias, emitido antes da mudanca pra 24h.
    const agora = Math.floor(Date.now() / 1000);
    const tokenAntigo = await new SignJWT({ userId: "user_1", householdId: "house_1" })
      .setProtectedHeader({ alg: "HS256" })
      .setIssuedAt(agora - SESSION_DURATION_SECONDS - 60)
      .setExpirationTime(agora + 29 * 24 * 60 * 60)
      .sign(encodedKey);

    expect(await decrypt(tokenAntigo)).toBeUndefined();
  });

  it("retorna undefined pra token expirado", async () => {
    // Assina um token com "exp" no passado direto pelo jose, ja que
    // encrypt() sempre usa 24h fixas e nao da pra simular expiracao por ele.
    const tokenExpirado = await new SignJWT({ userId: "user_1", householdId: "house_1" })
      .setProtectedHeader({ alg: "HS256" })
      .setIssuedAt(Math.floor(Date.now() / 1000) - 60)
      .setExpirationTime(Math.floor(Date.now() / 1000) - 30)
      .sign(encodedKey);

    expect(await decrypt(tokenExpirado)).toBeUndefined();
  });

  it("retorna undefined pra sessao ausente", async () => {
    expect(await decrypt(undefined)).toBeUndefined();
  });
});
