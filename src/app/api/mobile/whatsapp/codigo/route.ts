import { NextResponse } from "next/server";
import { getOptionalSession } from "@/lib/auth/dal";
import { digitosDoNumero, erro, linkWhatsApp, naoAutenticado } from "@/lib/api/mobile";
import { generateMyLinkCode } from "@/app/actions/whatsapp";

/**
 * Gera (ou substitui) o codigo de vinculacao: POST /api/mobile/whatsapp/codigo.
 * O usuario manda o codigo pro bot; o app faz polling em GET /api/mobile/whatsapp
 * ate `vinculo.linked` virar true (ou o codigo expirar).
 */
export async function POST() {
  const session = await getOptionalSession();
  if (!session) return naoAutenticado();

  try {
    const { code, expiraEm } = await generateMyLinkCode();
    const numeroBot = digitosDoNumero(process.env.WHATSAPP_DISPLAY_NUMBER);
    return NextResponse.json({ code, expiraEm, link: numeroBot ? linkWhatsApp(numeroBot, code) : null }, { status: 201 });
  } catch (err) {
    console.error(err);
    return erro("Não foi possível gerar o código.", 500);
  }
}
