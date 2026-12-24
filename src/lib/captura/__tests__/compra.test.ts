import { describe, expect, it } from "vitest";
import { campoDoCorpo, cartaoDaCarteira, idsDaCaptura, lerValor, textoDoCampo } from "../compra";

describe("campoDoCorpo", () => {
  it("acha o campo mesmo com a maiuscula e o acento que o teclado do iPhone coloca", () => {
    const corpo = { Valor: "R$ 10,00", "Cartão": "Nubank", " loja ": "Padaria" };
    expect(campoDoCorpo(corpo, "valor")).toBe("R$ 10,00");
    expect(campoDoCorpo(corpo, "cartao")).toBe("Nubank");
    expect(campoDoCorpo(corpo, "loja")).toBe("Padaria");
    expect(campoDoCorpo(corpo, "outro")).toBeUndefined();
  });
});

describe("textoDoCampo", () => {
  it("limpa espacos, corta textos longos e trata vazio como ausente", () => {
    expect(textoDoCampo("  PADARIA   DO  ZE ")).toBe("PADARIA DO ZE");
    expect(textoDoCampo("x".repeat(500))).toHaveLength(120);
    for (const v of ["", "   ", null, undefined, 10, {}]) expect(textoDoCampo(v)).toBeNull();
  });
});

describe("lerValor", () => {
  it.each([
    ["R$ 25,90", 25.9],
    ["R$\u00a025,90", 25.9],
    ["R$1.234,56", 1234.56],
    ["BRL 25.90", 25.9],
    ["25,90", 25.9],
    ["25.9", 25.9],
    ["7", 7],
    [25.9, 25.9],
    [1234, 1234],
    // Ruido de ponto flutuante: arredonda pra centavos.
    [0.1 + 0.2, 0.3],
  ])("le %s", (bruto, esperado) => {
    expect(lerValor(bruto)).toEqual({ ok: true, valor: esperado });
  });

  it.each([[undefined], [null], [""], ["  "], ["R$"], [{}], [NaN], [Infinity]])("sem valor: %s", (bruto) => {
    const leitura = lerValor(bruto);
    expect(leitura).toMatchObject({ ok: false });
    expect(!leitura.ok && leitura.erro).toContain("sem valor");
  });

  it.each([["-R$ 25,90"], ["R$ -25,90"], ["\u221225,90"], [-25.9]])("nao lanca estorno como gasto: %s", (bruto) => {
    const leitura = lerValor(bruto);
    expect(!leitura.ok && leitura.erro).toContain("estorno");
  });

  it.each([["US$ 10,00"], ["$10.00"], ["€ 10,00"], ["10 USD"], ["AR$ 500"]])("nao trata outra moeda como real: %s", (bruto) => {
    expect(lerValor(bruto).ok).toBe(false);
  });

  it.each([["R$ 0,00"], [0], ["R$ 9.000.000,00"]])("recusa valor fora da faixa: %s", (bruto) => {
    expect(lerValor(bruto).ok).toBe(false);
  });
});

describe("cartaoDaCarteira", () => {
  const nubank = { nome: "Nubank" };
  const itau = { nome: "Itaú" };

  it("casa quando o nome da Carteira contem o do Financ", () => {
    expect(cartaoDaCarteira("Nubank Mastercard Gold", [nubank, itau])).toBe(nubank);
    expect(cartaoDaCarteira("ITAU VISA INFINITE", [nubank, itau])).toBe(itau);
  });

  it("casa no sentido contrario so se houver um candidato", () => {
    const ana = { nome: "Nubank Ana" };
    const breno = { nome: "Nubank Breno" };
    expect(cartaoDaCarteira("Nubank", [ana, itau])).toBe(ana);
    expect(cartaoDaCarteira("Nubank", [ana, breno])).toBeNull();
    expect(cartaoDaCarteira("Nubank Breno", [ana, breno])).toBe(breno);
  });

  it("nao chuta: sem correspondencia, sem nome ou no debito fica sem cartao", () => {
    expect(cartaoDaCarteira("Santander", [nubank])).toBeNull();
    expect(cartaoDaCarteira(null, [nubank])).toBeNull();
    expect(cartaoDaCarteira("Nubank Débito", [nubank])).toBeNull();
    expect(cartaoDaCarteira("Nubank", [])).toBeNull();
  });
});

describe("idsDaCaptura", () => {
  const compra = { userId: "u1", valor: 25.9, loja: "Padaria", cartao: "Nubank" };
  const t = (iso: string) => new Date(`2026-12-24T${iso}Z`);

  it("dois avisos seguidos tem id em comum, mesmo na virada da janela", () => {
    const [primeiro] = idsDaCaptura(compra, t("12:00:29.900"));
    expect(idsDaCaptura(compra, t("12:00:29.950"))).toContain(primeiro);
    expect(idsDaCaptura(compra, t("12:00:30.100"))).toContain(primeiro);
  });

  it("a mesma compra um minuto depois e uma compra nova", () => {
    const [primeiro] = idsDaCaptura(compra, t("12:00:00.000"));
    expect(idsDaCaptura(compra, t("12:01:00.000"))).not.toContain(primeiro);
  });

  it("qualquer diferenca de pessoa, valor, loja ou cartao e outra compra", () => {
    const agora = t("12:00:00.000");
    const [base] = idsDaCaptura(compra, agora);
    for (const outra of [{ userId: "u2" }, { valor: 25.91 }, { loja: "Bar" }, { loja: null }, { cartao: null }]) {
      expect(idsDaCaptura({ ...compra, ...outra }, agora)).not.toContain(base);
    }
  });
});
