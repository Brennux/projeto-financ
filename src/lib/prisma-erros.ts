/**
 * Violacao de unicidade do Prisma (P2002).
 *
 * Nao usa `instanceof Prisma.PrismaClientKnownRequestError`: em dev o client
 * fica guardado em `global` (src/lib/prisma.ts) e o Next carrega o
 * `@/generated/prisma` mais de uma vez (server actions x rotas de API), entao
 * o erro pode vir de uma copia da classe diferente da importada aqui -- o
 * instanceof da falso e o erro "email ja existe" vira um 500.
 */
export function ehViolacaoDeUnicidade(err: unknown): boolean {
  return typeof err === "object" && err !== null && (err as { code?: unknown }).code === "P2002";
}
