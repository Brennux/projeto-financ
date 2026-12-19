import { format } from "date-fns";
import { ptBR } from "date-fns/locale";
import { FUSO_DO_APP } from "@/lib/recorrencias/datas";

/**
 * Mes como texto "yyyy-MM" -- o formato do ?mes= da URL.
 *
 * O mes trafega entre servidor e navegador SEMPRE como esse texto, nunca
 * como Date: na Vercel o servidor roda em UTC, entao o "dia 1 a meia-noite"
 * dele chega no navegador do Brasil (UTC-3) como 30 do mes anterior, as 21h
 * -- e o filtro mostrava o mes errado e travava no "proximo mes".
 */
export type ChaveMes = string;

const FORMATO = /^\d{4}-(0[1-9]|1[0-2])$/;

export const MESES_CURTOS = ["Jan", "Fev", "Mar", "Abr", "Mai", "Jun", "Jul", "Ago", "Set", "Out", "Nov", "Dez"] as const;

export function chaveValida(valor: string | null | undefined): valor is ChaveMes {
  return typeof valor === "string" && FORMATO.test(valor);
}

/** `mes` de 1 a 12. */
export function chaveDoMes(ano: number, mes: number): ChaveMes {
  return `${ano}-${String(mes).padStart(2, "0")}`;
}

export function partesDaChave(chave: ChaveMes): { ano: number; mes: number } {
  const [ano, mes] = chave.split("-").map(Number);
  return { ano, mes };
}

/** Aritmetica pura de calendario -- sem Date, sem fuso. */
export function somarMeses(chave: ChaveMes, quantidade: number): ChaveMes {
  const { ano, mes } = partesDaChave(chave);
  const total = ano * 12 + (mes - 1) + quantidade;
  return chaveDoMes(Math.floor(total / 12), (total % 12) + 1);
}

/** Mes de hoje no Brasil, independente do fuso de quem roda (servidor UTC ou navegador). */
export function mesAtualNoApp(agora: Date = new Date()): ChaveMes {
  // en-CA formata como "2026-12".
  return new Intl.DateTimeFormat("en-CA", { timeZone: FUSO_DO_APP, year: "numeric", month: "2-digit" }).format(agora);
}

/** O `?mes=` da URL, ou o mes atual se vier ausente ou invalido. */
export function chaveDoParametro(valor: string | null | undefined): ChaveMes {
  return chaveValida(valor) ? valor : mesAtualNoApp();
}

/**
 * Dia 1 do mes a meia-noite NO FUSO DE QUEM RODA -- e o que as consultas do
 * servidor (startOfMonth/endOfMonth do date-fns) esperam. Use so de um lado
 * (no servidor); pro navegador, mande a chave.
 */
export function dataDoMes(chave: ChaveMes): Date {
  return new Date(`${chave}-01T00:00:00`);
}

/** "Dezembro de 2026". */
export function rotuloMes(chave: ChaveMes): string {
  const texto = format(dataDoMes(chave), "MMMM 'de' yyyy", { locale: ptBR });
  return texto.charAt(0).toUpperCase() + texto.slice(1);
}
