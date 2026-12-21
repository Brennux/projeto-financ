import { describe, expect, it } from "vitest";
import {
  campoBooleano,
  cartaoParaMobile,
  digitosDoNumero,
  linkWhatsApp,
  origemDaRequisicao,
  respostaDaAcao,
  totalDosOrcamentos,
  urlDoConvite,
} from "../mobile";

describe("cartaoParaMobile", () => {
  it("calcula limite disponivel e o comprometido nas proximas faturas", () => {
    const c = cartaoParaMobile({ limite: 1000, limiteUsado: 250.1, proximas: [{ total: 100.1 }, { total: 50.2 }] });
    expect(c.limiteDisponivel).toBe(749.9);
    expect(c.comprometido).toBe(150.3);
  });

  it("sem limite, disponivel e null; estourado, nunca negativo", () => {
    expect(cartaoParaMobile({ limite: null, limiteUsado: 10, proximas: [] }).limiteDisponivel).toBeNull();
    expect(cartaoParaMobile({ limite: 100, limiteUsado: 150, proximas: [] }).limiteDisponivel).toBe(0);
  });
});

describe("totalDosOrcamentos", () => {
  it("soma e classifica como o velocimetro do site", () => {
    expect(totalDosOrcamentos([{ limite: 100, gasto: 50 }, { limite: 100, gasto: 30 }])).toEqual({
      limite: 200,
      gasto: 80,
      percentual: 0.4,
      status: "good",
    });
    expect(totalDosOrcamentos([{ limite: 100, gasto: 80 }]).status).toBe("warning");
    expect(totalDosOrcamentos([{ limite: 100, gasto: 120 }]).status).toBe("critical");
  });

  it("sem orcamento, status null", () => {
    expect(totalDosOrcamentos([])).toEqual({ limite: 0, gasto: 0, percentual: 0, status: null });
  });
});

describe("links", () => {
  it("monta o convite sem barra duplicada", () => {
    expect(urlDoConvite("https://app.exemplo.com/", "abc")).toBe("https://app.exemplo.com/invite/abc");
  });

  it("usa os cabecalhos do proxy quando existem", () => {
    const atras = new Request("http://localhost:3000/api/x", {
      headers: { "x-forwarded-host": "app.exemplo.com", "x-forwarded-proto": "https" },
    });
    expect(origemDaRequisicao(atras)).toBe("https://app.exemplo.com");
    expect(origemDaRequisicao(new Request("http://192.168.0.10:3000/api/x"))).toBe("http://192.168.0.10:3000");
  });

  it("numero do bot so com digitos e link do wa.me com o codigo", () => {
    expect(digitosDoNumero("+55 94 93300-5887")).toBe("5594933005887");
    expect(digitosDoNumero("")).toBeNull();
    expect(digitosDoNumero(undefined)).toBeNull();
    expect(linkWhatsApp("5594933005887", "123456")).toBe("https://wa.me/5594933005887?text=123456");
  });
});

describe("corpo e respostas", () => {
  it("le so booleanos de verdade", () => {
    expect(campoBooleano({ ativo: false }, "ativo")).toBe(false);
    expect(campoBooleano({ ativo: "false" }, "ativo")).toBeUndefined();
    expect(campoBooleano(null, "ativo")).toBeUndefined();
  });

  it("converte o resultado da acao em resposta", async () => {
    const ok = respostaDaAcao({ ok: true }, 201);
    expect(ok.status).toBe(201);
    expect(await ok.json()).toEqual({ ok: true });

    const falha = respostaDaAcao({ ok: false, erro: "Cartão não encontrado." });
    expect(falha.status).toBe(400);
    expect(await falha.json()).toEqual({ error: "Cartão não encontrado." });
  });
});
