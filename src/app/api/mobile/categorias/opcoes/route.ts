import { NextResponse } from "next/server";
import { CHAVES_COR, CORES_CATEGORIA, CORES_CATEGORIA_ROTULO } from "@/lib/categorias/cores";
import { CHAVES_ICONE } from "@/lib/categorias/icones";
import { CATEGORIA_FALLBACK } from "@/lib/categorias/padrao";

/**
 * Cores e icones que uma categoria (ou cartao, no caso da cor) pode usar:
 * GET /api/mobile/categorias/opcoes. Publico -- e so a paleta fixa do app.
 */
export function GET() {
  return NextResponse.json({
    cores: CHAVES_COR.map((chave) => ({ chave, rotulo: CORES_CATEGORIA_ROTULO[chave], ...CORES_CATEGORIA[chave] })),
    icones: CHAVES_ICONE,
    categoriaFallback: CATEGORIA_FALLBACK,
  });
}
