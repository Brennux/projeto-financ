import { describe, expect, it } from "vitest";
import {
  LIMITES,
  bloqueioMaisLongo,
  errosSeguidos,
  fimDoBloqueio,
  mensagemBloqueio,
} from "../limite-tentativas";

const agora = new Date("2026-11-30T12:00:00Z");
const minutosAtras = (m: number) => new Date(agora.getTime() - m * 60 * 1000);

describe("fimDoBloqueio", () => {
  const limite = LIMITES.loginEmailIp; // 5 em 15 min

  it("nao bloqueia abaixo do maximo", () => {
    expect(fimDoBloqueio([1, 2, 3, 4].map(minutosAtras), limite)).toBeNull();
  });

  it("bloqueia ao atingir o maximo, ate a mais antiga sair da janela", () => {
    const tentativas = [1, 2, 3, 4, 10].map(minutosAtras);
    // A mais antiga (10 min atras) sai da janela de 15 min daqui a 5 min.
    expect(fimDoBloqueio(tentativas, limite)).toEqual(new Date(agora.getTime() + 5 * 60 * 1000));
  });

  it("usa a N-esima mais recente quando vem mais tentativas que o maximo", () => {
    const tentativas = [1, 2, 3, 4, 5, 14].map(minutosAtras);
    expect(fimDoBloqueio(tentativas, limite)).toEqual(new Date(minutosAtras(5).getTime() + limite.janelaMs));
  });
});

describe("errosSeguidos", () => {
  it("conta todos quando nao houve acerto", () => {
    const tentativas = [1, 2, 3].map((m) => ({ sucesso: false, criadoEm: minutosAtras(m) }));
    expect(errosSeguidos(tentativas)).toHaveLength(3);
  });

  it("zera a contagem no ultimo acerto", () => {
    const tentativas = [
      { sucesso: false, criadoEm: minutosAtras(1) },
      { sucesso: true, criadoEm: minutosAtras(2) },
      { sucesso: false, criadoEm: minutosAtras(3) },
      { sucesso: false, criadoEm: minutosAtras(4) },
    ];
    expect(errosSeguidos(tentativas)).toEqual([minutosAtras(1)]);
  });

  it("4 erros, acerto e mais 1 erro nao chega a bloquear", () => {
    const tentativas = [
      { sucesso: false, criadoEm: minutosAtras(1) },
      { sucesso: true, criadoEm: minutosAtras(2) },
      ...[3, 4, 5, 6].map((m) => ({ sucesso: false, criadoEm: minutosAtras(m) })),
    ];
    expect(fimDoBloqueio(errosSeguidos(tentativas), LIMITES.loginEmailIp)).toBeNull();
  });
});

describe("bloqueioMaisLongo", () => {
  it("retorna null sem bloqueios", () => {
    expect(bloqueioMaisLongo(null, null)).toBeNull();
  });

  it("retorna o que termina por ultimo", () => {
    const cedo = minutosAtras(-5);
    const tarde = minutosAtras(-10);
    expect(bloqueioMaisLongo(cedo, null, tarde)).toBe(tarde);
  });
});

describe("mensagemBloqueio", () => {
  it("arredonda os minutos pra cima", () => {
    expect(mensagemBloqueio(new Date(agora.getTime() + 61 * 1000), agora)).toBe(
      "Muitas tentativas. Tente de novo em 2 minutos.",
    );
  });

  it("usa singular e nunca mostra 0 minutos", () => {
    expect(mensagemBloqueio(new Date(agora.getTime() + 10 * 1000), agora)).toBe(
      "Muitas tentativas. Tente de novo em 1 minuto.",
    );
    expect(mensagemBloqueio(minutosAtras(1), agora)).toBe("Muitas tentativas. Tente de novo em 1 minuto.");
  });
});
