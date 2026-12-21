import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  experimental: {
    // Reaproveita por 30s paginas dinamicas ja visitadas no cache do
    // navegador -- ir e voltar entre rotas fica instantaneo. Mutacoes ja
    // chamam router.refresh(), que limpa esse cache.
    staleTimes: { dynamic: 30 },
  },
  // PWA (o app Flutter compilado pra web) mora em public/app -- gerado por
  // `npm run pwa:build`. /app abre o index.html dele.
  async rewrites() {
    return [{ source: "/app", destination: "/app/index.html" }];
  },
  async headers() {
    return [
      {
        source: "/:path*",
        headers: [
          // Nenhum site pode embutir o app num iframe (clickjacking: tela de
          // login invisivel por cima de outra pagina capturando cliques).
          { key: "X-Frame-Options", value: "DENY" },
          { key: "Content-Security-Policy", value: "frame-ancestors 'none'" },
          // Navegador nao "adivinha" tipo de arquivo diferente do declarado.
          { key: "X-Content-Type-Options", value: "nosniff" },
          // Nao manda a URL (ex.: /invite/<token>) pra sites externos.
          { key: "Referrer-Policy", value: "same-origin" },
          // Forca HTTPS por 2 anos depois da primeira visita.
          { key: "Strict-Transport-Security", value: "max-age=63072000" },
          // O app nao usa camera, microfone nem localizacao.
          { key: "Permissions-Policy", value: "camera=(), microphone=(), geolocation=()" },
        ],
      },
    ];
  },
};

export default nextConfig;
