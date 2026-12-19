import { describe, expect, it } from "vitest";
import { mesDoParametro } from "../mes";

describe("mesDoParametro", () => {
  it("le YYYY-MM como o dia 1 daquele mes", () => {
    const data = mesDoParametro("2026-03");
    expect(data.getFullYear()).toBe(2026);
    expect(data.getMonth()).toBe(2);
    expect(data.getDate()).toBe(1);
  });

  it("cai no mes atual pra valor ausente ou invalido", () => {
    const hoje = new Date();
    for (const valor of [null, undefined, "", "2026-13", "2026-3", "marco", "2026-03-01"]) {
      const data = mesDoParametro(valor);
      expect(data.getFullYear()).toBe(hoje.getFullYear());
      expect(data.getMonth()).toBe(hoje.getMonth());
    }
  });
});
