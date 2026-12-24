import { describe, expect, it } from "vitest";
import { chaveDoCabecalho, hashDaChave, novaChave, sufixoDaChave } from "../chave";

describe("chave de captura", () => {
  it("gera chaves diferentes que o proprio cabecalho reconhece", () => {
    const chaves = Array.from({ length: 50 }, novaChave);
    expect(new Set(chaves).size).toBe(50);
    for (const chave of chaves) {
      expect(chaveDoCabecalho(`Bearer ${chave}`)).toBe(chave);
      expect(chave.endsWith(sufixoDaChave(chave))).toBe(true);
    }
  });

  it("aceita a chave colada sem o Bearer ou com espacos sobrando", () => {
    const chave = novaChave();
    expect(chaveDoCabecalho(chave)).toBe(chave);
    expect(chaveDoCabecalho(`  bearer   ${chave} `)).toBe(chave);
  });

  it("recusa o que nao e uma chave de captura (inclusive o token de sessao)", () => {
    for (const texto of [null, undefined, "", "Bearer", "Bearer fin_", "Bearer fin_curta", "Bearer eyJhbGci.eyJ1c2Vy.abc"]) {
      expect(chaveDoCabecalho(texto)).toBeNull();
    }
    expect(chaveDoCabecalho(`Bearer ${novaChave()}x`)).toBeNull();
  });

  it("o hash nao contem a chave e e sempre o mesmo pra mesma chave", () => {
    const chave = novaChave();
    expect(hashDaChave(chave)).toMatch(/^[0-9a-f]{64}$/);
    expect(hashDaChave(chave)).toBe(hashDaChave(chave));
    expect(hashDaChave(chave)).not.toBe(hashDaChave(novaChave()));
  });
});
