-- CreateEnum
CREATE TYPE "AuthAttemptTipo" AS ENUM ('login', 'signup');

-- CreateTable
CREATE TABLE "AuthAttempt" (
    "id" TEXT NOT NULL,
    "tipo" "AuthAttemptTipo" NOT NULL,
    "email" TEXT NOT NULL,
    "ip" TEXT NOT NULL,
    "sucesso" BOOLEAN NOT NULL DEFAULT false,
    "criadoEm" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "AuthAttempt_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "AuthAttempt_email_ip_criadoEm_idx" ON "AuthAttempt"("email", "ip", "criadoEm");

-- CreateIndex
CREATE INDEX "AuthAttempt_ip_criadoEm_idx" ON "AuthAttempt"("ip", "criadoEm");

-- CreateIndex
CREATE INDEX "AuthAttempt_criadoEm_idx" ON "AuthAttempt"("criadoEm");

