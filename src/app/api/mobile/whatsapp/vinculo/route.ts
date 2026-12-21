import { NextResponse } from "next/server";
import { getOptionalSession } from "@/lib/auth/dal";
import { erro, naoAutenticado } from "@/lib/api/mobile";
import { unlinkMyWhatsApp } from "@/app/actions/whatsapp";

/** Desvincular o numero do usuario: DELETE /api/mobile/whatsapp/vinculo */
export async function DELETE() {
  const session = await getOptionalSession();
  if (!session) return naoAutenticado();

  try {
    return NextResponse.json(await unlinkMyWhatsApp());
  } catch (err) {
    console.error(err);
    return erro("Não foi possível desvincular o número.", 500);
  }
}
