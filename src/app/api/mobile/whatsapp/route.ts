import { NextResponse } from "next/server";
import { getOptionalSession } from "@/lib/auth/dal";
import { getOrCreateSession } from "@/lib/whatsapp/session";
import { digitosDoNumero, erro, naoAutenticado } from "@/lib/api/mobile";
import { getMyLinkStatus } from "@/app/actions/whatsapp";

/**
 * Tela do WhatsApp: GET /api/mobile/whatsapp -- vinculo do numero do
 * usuario + status do bot (a pilula do cabecalho do site). Tambem serve de
 * polling enquanto um codigo de vinculacao esta pendente.
 */
export async function GET() {
  const session = await getOptionalSession();
  if (!session) return naoAutenticado();

  try {
    const [vinculo, bot] = await Promise.all([getMyLinkStatus(), getOrCreateSession()]);
    const numeroExibicao = process.env.WHATSAPP_DISPLAY_NUMBER?.trim() || null;
    return NextResponse.json({
      vinculo,
      bot: { status: bot.status, phoneNumber: bot.phoneNumber },
      numeroBot: numeroExibicao,
      numeroBotDigitos: digitosDoNumero(numeroExibicao),
    });
  } catch (err) {
    console.error(err);
    return erro("Erro ao carregar o WhatsApp", 500);
  }
}
