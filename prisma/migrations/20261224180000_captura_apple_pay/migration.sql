-- AlterTable
ALTER TABLE "Transaction" ADD COLUMN     "capturaId" TEXT;

-- CreateTable
CREATE TABLE "ChaveCaptura" (
    "id" TEXT NOT NULL,
    "userId" TEXT NOT NULL,
    "hash" TEXT NOT NULL,
    "sufixo" TEXT NOT NULL,
    "criadaEm" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "ultimoUsoEm" TIMESTAMP(3),

    CONSTRAINT "ChaveCaptura_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "ChaveCaptura_userId_key" ON "ChaveCaptura"("userId");

-- CreateIndex
CREATE UNIQUE INDEX "ChaveCaptura_hash_key" ON "ChaveCaptura"("hash");

-- CreateIndex
CREATE UNIQUE INDEX "Transaction_capturaId_key" ON "Transaction"("capturaId");

-- AddForeignKey
ALTER TABLE "ChaveCaptura" ADD CONSTRAINT "ChaveCaptura_userId_fkey" FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
