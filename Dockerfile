# Imagem do worker do WhatsApp (Fly.io) -- o app Next.js roda na Vercel, nao
# aqui. node:20-slim (Debian) em vez de alpine porque uma dependencia do
# baileys (libsignal) pode precisar compilar binario nativo, e prebuilds
# costumam mirar glibc, nao musl.
FROM node:20-slim

WORKDIR /app

COPY package.json package-lock.json ./
RUN npm ci

COPY tsconfig.json ./
COPY prisma ./prisma
COPY src ./src

RUN npx prisma generate

# `node --import tsx` roda o TypeScript num processo Node so. O antigo
# `npx tsx` subia 3 (npm do npx, CLI do tsx e o node do script), gastando
# memoria a toa numa maquina pequena.
CMD ["node", "--import", "tsx", "src/worker/whatsapp-worker.ts"]
