// Regras do limite de tentativas de login/cadastro -- funcoes puras, sem
// banco, pra dar pra testar. Quem consulta e grava e src/lib/auth/tentativas.ts.

const MINUTO_MS = 60 * 1000;

export const LIMITES = {
  // Erros seguidos do mesmo email no mesmo IP. Nunca bloqueia so pelo email:
  // senao qualquer um trancaria a conta de outra pessoa de proposito.
  loginEmailIp: { maximo: 5, janelaMs: 15 * MINUTO_MS },
  // Erros do mesmo IP em qualquer email -- pega quem testa muitas contas.
  loginIp: { maximo: 20, janelaMs: 15 * MINUTO_MS },
  // Cadastros do mesmo IP (com ou sem sucesso) -- cada um cria um grupo
  // familiar e o erro de email repetido revela quais contas existem.
  signupIp: { maximo: 10, janelaMs: 60 * MINUTO_MS },
} as const;

// Quanto tempo o historico fica guardado (so precisa cobrir as janelas
// acima; o resto e pra investigar ataque recente).
export const RETENCAO_MS = 7 * 24 * 60 * MINUTO_MS;

export interface Limite {
  maximo: number;
  janelaMs: number;
}

/**
 * Recebe as datas das tentativas que contam pro limite, mais recentes
 * primeiro e ja filtradas pela janela. Retorna quando o bloqueio termina, ou
 * null se nao ha bloqueio. O bloqueio dura ate a mais antiga das `maximo`
 * ultimas tentativas sair da janela.
 */
export function fimDoBloqueio(tentativas: Date[], limite: Limite): Date | null {
  if (tentativas.length < limite.maximo) return null;
  return new Date(tentativas[limite.maximo - 1].getTime() + limite.janelaMs);
}

/**
 * Erros seguidos desde o ultimo login certo (mais recentes primeiro). Acertar
 * a senha zera a contagem -- quem errou 4 vezes, entrou e depois errou de novo
 * nao deve ser bloqueado.
 */
export function errosSeguidos(tentativas: { sucesso: boolean; criadoEm: Date }[]): Date[] {
  const ultimoAcerto = tentativas.findIndex((t) => t.sucesso);
  const erros = ultimoAcerto === -1 ? tentativas : tentativas.slice(0, ultimoAcerto);
  return erros.map((t) => t.criadoEm);
}

/** O que terminar por ultimo entre varios bloqueios (null = nenhum). */
export function bloqueioMaisLongo(...fins: (Date | null)[]): Date | null {
  return fins.reduce<Date | null>((maior, fim) => (fim && (!maior || fim > maior) ? fim : maior), null);
}

export function mensagemBloqueio(fim: Date, agora: Date = new Date()): string {
  const minutos = Math.max(1, Math.ceil((fim.getTime() - agora.getTime()) / MINUTO_MS));
  return `Muitas tentativas. Tente de novo em ${minutos} ${minutos === 1 ? "minuto" : "minutos"}.`;
}
