import { describe, expect, it } from "vitest";
import { chaveDoParametro, chaveValida, mesAtualNoApp, partesDaChave, rotuloMes, somarMeses } from "../mes";

describe("somarMeses", () => {
  it("avanca e volta virando o ano", () => {
    expect(somarMeses("2026-11", 1)).toBe("2026-12");
    expect(somarMeses("2026-12", 1)).toBe("2027-01");
    expect(somarMeses("2027-01", -1)).toBe("2026-12");
    expect(somarMeses("2026-03", -15)).toBe("2024-12");
    expect(somarMeses("2026-03", 24)).toBe("2028-03");
  });

  it("nunca fica parado no mesmo mes (o bug do filtro em producao)", () => {
    let mes = "2026-01";
    for (let i = 0; i < 24; i++) {
      const proximo = somarMeses(mes, 1);
      expect(proximo).not.toBe(mes);
      mes = proximo;
    }
    expect(mes).toBe("2028-01");
  });
});

describe("mesAtualNoApp", () => {
  it("usa o fuso do Brasil, nao o de quem roda", () => {
    // 1h da manha UTC do dia 1/12 ainda e 30/11 a noite no Brasil.
    expect(mesAtualNoApp(new Date("2026-12-01T01:00:00Z"))).toBe("2026-11");
    expect(mesAtualNoApp(new Date("2026-12-01T03:00:00Z"))).toBe("2026-12");
    expect(mesAtualNoApp(new Date("2027-01-01T02:59:00Z"))).toBe("2026-12");
  });
});

describe("chaveValida / chaveDoParametro", () => {
  it("aceita so yyyy-MM", () => {
    expect(chaveValida("2026-12")).toBe(true);
    for (const v of [null, undefined, "", "2026-13", "2026-00", "2026-1", "2026-12-01", "dez"]) {
      expect(chaveValida(v)).toBe(false);
    }
  });

  it("cai no mes atual pra valor invalido", () => {
    expect(chaveDoParametro("2025-07")).toBe("2025-07");
    expect(chaveDoParametro("lixo")).toBe(mesAtualNoApp());
  });
});

it("partesDaChave e rotuloMes", () => {
  expect(partesDaChave("2026-03")).toEqual({ ano: 2026, mes: 3 });
  expect(rotuloMes("2026-03")).toBe("Março de 2026");
});
