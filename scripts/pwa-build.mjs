// Compila o app Flutter (mobile/) pra web e copia pra public/app, onde o
// Next.js serve como PWA em /app. A Vercel nao tem Flutter: rode isto na sua
// maquina e faca commit de public/app junto com a mudanca do app.
//
//   npm run pwa:build

import { execSync } from "node:child_process";
import { cpSync, rmSync } from "node:fs";
import { join } from "node:path";

const raiz = process.cwd();
const mobile = join(raiz, "mobile");
const destino = join(raiz, "public", "app");

execSync(
  // --no-web-resources-cdn: o CanvasKit vai junto, sem depender do CDN do Google.
  // Sem API_URL o app fala com o mesmo dominio de onde foi aberto (ver lib/config.dart).
  "flutter build web --release --base-href /app/ --no-web-resources-cdn",
  { cwd: mobile, stdio: "inherit" },
);

rmSync(destino, { recursive: true, force: true });
cpSync(join(mobile, "build", "web"), destino, {
  recursive: true,
  // Fica de fora: a previa de iPhone (tool/previa_iphone, so desenvolvimento),
  // simbolos/source maps de depuracao e as variantes do motor grafico que o
  // build JS nunca carrega (skwasm = build --wasm; wimp/webparagraph = experimentais).
  // Ficam canvaskit/canvaskit.* (Safari/Firefox) e canvaskit/chromium (Chrome).
  filter: (origem) =>
    !/[\\/](iphone\.html|servidor\.mjs|webparagraph)$/.test(origem) &&
    !/[\\/](skwasm[^\\/]*|wimp[^\\/]*)$/.test(origem) &&
    !/\.(symbols|map)$/.test(origem),
});

console.log(`PWA copiado para ${destino}`);
