// Previa de iPhone no navegador (sem Mac): serve o build web do app dentro de
// uma moldura de iPhone e repassa /api/* pro Next.js local. Assim o app e a
// API ficam na mesma origem e nao precisa de CORS. So pra desenvolvimento.
//
//   flutter build web --dart-define=API_URL=http://localhost:8090 --dart-define=PLATAFORMA=ios
//   node tool/previa_iphone/servidor.mjs
//   abra http://localhost:8090
//
// Variaveis: PORTA (padrao 8090), API (padrao http://localhost:3000).
import { createReadStream, existsSync, statSync } from "node:fs";
import { createServer, request as httpRequest } from "node:http";
import { dirname, extname, join, normalize, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const aqui = dirname(fileURLToPath(import.meta.url));
const pastaBuild = resolve(aqui, "../../build/web");
const moldura = join(aqui, "iphone.html");
const porta = Number(process.env.PORTA ?? 8090);
const api = new URL(process.env.API ?? "http://localhost:3000");

const tipos = {
  ".html": "text/html; charset=utf-8",
  ".js": "text/javascript; charset=utf-8",
  ".mjs": "text/javascript; charset=utf-8",
  ".json": "application/json; charset=utf-8",
  ".wasm": "application/wasm",
  ".png": "image/png",
  ".ico": "image/x-icon",
  ".svg": "image/svg+xml",
  ".otf": "font/otf",
  ".ttf": "font/ttf",
  ".frag": "application/octet-stream",
  ".bin": "application/octet-stream",
};

function servirArquivo(caminho, res) {
  res.writeHead(200, {
    "Content-Type": tipos[extname(caminho)] ?? "application/octet-stream",
    "Cache-Control": "no-store",
  });
  createReadStream(caminho).pipe(res);
}

function repassarParaApi(req, res) {
  const proxy = httpRequest(
    {
      hostname: api.hostname,
      port: api.port || 80,
      path: req.url,
      method: req.method,
      headers: { ...req.headers, host: api.host },
    },
    (resposta) => {
      res.writeHead(resposta.statusCode ?? 502, resposta.headers);
      resposta.pipe(res);
    },
  );
  proxy.on("error", () => {
    res.writeHead(502, { "Content-Type": "application/json; charset=utf-8" });
    res.end(JSON.stringify({ error: `Servidor da API fora do ar (${api.origin}). Rode npm run dev.` }));
  });
  req.pipe(proxy);
}

createServer((req, res) => {
  const url = new URL(req.url ?? "/", "http://localhost");

  if (url.pathname.startsWith("/api/")) return repassarParaApi(req, res);
  if (url.pathname === "/") return servirArquivo(moldura, res);

  // O app em si fica em /app/ (carregado no iframe da moldura).
  if (url.pathname === "/app") {
    res.writeHead(302, { Location: "/app/" });
    return res.end();
  }
  if (url.pathname.startsWith("/app/")) {
    if (!existsSync(join(pastaBuild, "index.html"))) {
      res.writeHead(503, { "Content-Type": "text/plain; charset=utf-8" });
      return res.end("Build web nao encontrado. Rode o flutter build web (ver mobile/README.md).");
    }
    const relativo = normalize(decodeURIComponent(url.pathname.slice("/app/".length)));
    const arquivo = join(pastaBuild, relativo);
    // Nada fora da pasta do build (ex.: /app/../../.env).
    if (!arquivo.startsWith(pastaBuild)) {
      res.writeHead(403);
      return res.end();
    }
    const existe = existsSync(arquivo) && statSync(arquivo).isFile();
    return servirArquivo(existe ? arquivo : join(pastaBuild, "index.html"), res);
  }

  res.writeHead(404);
  res.end();
}).listen(porta, "127.0.0.1", () => {
  console.log(`Previa de iPhone em http://localhost:${porta}  (API: ${api.origin})`);
});
