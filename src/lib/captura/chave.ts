import { createHash, randomBytes } from "node:crypto";

/**
 * Chave da captura de compras (Apple Pay). Nao e a sessao do app: a sessao
 * dura 24h e abre tudo; esta nao expira, porque a automacao do iPhone roda
 * sozinha, e em troca so serve pra lancar compra -- nao le nem apaga nada.
 */
const PREFIXO = "fin_";

export function novaChave(): string {
  return PREFIXO + randomBytes(32).toString("base64url");
}

/**
 * SHA-256 simples basta (sem bcrypt): sao 256 bits aleatorios, nao uma senha
 * que da pra adivinhar por tentativa.
 */
export function hashDaChave(chave: string): string {
  return createHash("sha256").update(chave).digest("hex");
}

export function sufixoDaChave(chave: string): string {
  return chave.slice(-4);
}

/** Le a chave do cabecalho Authorization, com ou sem o "Bearer " na frente. */
export function chaveDoCabecalho(authorization: string | null | undefined): string | null {
  return authorization?.match(/^\s*(?:Bearer\s+)?(fin_[A-Za-z0-9_-]{43})\s*$/i)?.[1] ?? null;
}
