import { chaveDoParametro, dataDoMes } from "@/lib/periodo/mes";

/**
 * Le o parametro `?mes=YYYY-MM` das rotas de API. Ausente ou invalido =
 * mes atual no Brasil (mesma regra do dashboard do site).
 */
export function mesDoParametro(mes: string | null | undefined): Date {
  return dataDoMes(chaveDoParametro(mes));
}
