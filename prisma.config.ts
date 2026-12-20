import "dotenv/config";
import { defineConfig } from "prisma/config";

// O CLI (migrate deploy) precisa da conexao DIRETA: o pooler do Neon
// (PgBouncer em modo transacao) nao segura o pg_advisory_lock que o
// migrate usa, e o build da Vercel trava com P1002. A integracao do Neon
// na Vercel cria DATABASE_URL_UNPOOLED; localmente cai no DATABASE_URL.
// O app em runtime continua usando DATABASE_URL (pooler) em src/lib/prisma.ts.
const url = process.env.DATABASE_URL_UNPOOLED || process.env.DATABASE_URL;
if (!url) throw new Error("Defina DATABASE_URL (ou DATABASE_URL_UNPOOLED).");

export default defineConfig({
  schema: "prisma/schema.prisma",
  migrations: {
    path: "prisma/migrations",
  },
  datasource: {
    url,
  },
});
