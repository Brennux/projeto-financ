import "dotenv/config";
import { defineConfig } from "prisma/config";

// O CLI (migrate deploy) precisa da conexao DIRETA: o pooler do Neon
// (PgBouncer em modo transacao) nao segura o pg_advisory_lock que o
// migrate usa, e o build da Vercel trava com P1002. A integracao do Neon
// na Vercel cria DATABASE_URL_UNPOOLED; sem ela, tira o "-pooler" do host
// do Neon (o endereco direto e o mesmo sem esse sufixo). Localmente
// (Postgres do Docker) o DATABASE_URL passa sem mudanca.
// O app em runtime continua usando DATABASE_URL (pooler) em src/lib/prisma.ts.
function urlDireta(): string | undefined {
  if (process.env.DATABASE_URL_UNPOOLED) return process.env.DATABASE_URL_UNPOOLED;
  const url = process.env.DATABASE_URL;
  if (!url) return undefined;
  try {
    const u = new URL(url);
    if (u.hostname.endsWith(".neon.tech")) u.hostname = u.hostname.replace("-pooler.", ".");
    return u.toString();
  } catch {
    return url;
  }
}

const url = urlDireta();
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
