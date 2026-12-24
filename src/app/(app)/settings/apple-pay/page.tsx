import { headers } from "next/headers";
import { ApplePayPanel } from "@/components/settings/ApplePayPanel";
import { PageContainer } from "@/components/shared/PageContainer";
import { PageHeader } from "@/components/shared/PageHeader";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { origemDaRequisicao } from "@/lib/api/mobile";
import { verifySession } from "@/lib/auth/dal";
import { getStatusDaChave } from "@/lib/captura/server";
import { getCartoes } from "@/lib/cartoes/server";

/** Endereco por onde a pessoa abriu o site -- e nele que o iPhone vai mandar as compras. */
async function origemDoSite(): Promise<string> {
  const h = await headers();
  return origemDaRequisicao(new Request(`http://${h.get("host") ?? "localhost"}`, { headers: h }));
}

export default async function ApplePaySettingsPage() {
  const session = await verifySession();
  const [status, cartoes, origem] = await Promise.all([
    getStatusDaChave(session.userId),
    getCartoes(session.householdId),
    origemDoSite(),
  ]);
  const soNesteComputador = ["localhost", "127.0.0.1", "[::1]"].includes(new URL(origem).hostname);

  return (
    <PageContainer className="max-w-2xl">
      <PageHeader
        title="Apple Pay"
        description="Pagou por aproximação com o iPhone, o gasto entra sozinho no Financ."
        backHref="/cards"
        backLabel="← Voltar aos cartões"
      />

      <Card>
        <CardHeader>
          <CardTitle>1. Sua chave</CardTitle>
        </CardHeader>
        <CardContent className="flex flex-col gap-4">
          <p className="text-sm text-muted-foreground">
            A chave identifica você e só serve pra lançar compras: não dá acesso aos seus dados. Cada pessoa gera a sua.
            Abra esta página no próprio iPhone pra copiar e colar mais fácil.
          </p>
          {soNesteComputador && (
            <p className="rounded-lg border border-border/70 bg-muted/40 p-3 text-sm">
              Você está no endereço local ({origem}), que o iPhone não alcança. Pra configurar de verdade, abra esta
              página pelo endereço do site publicado.
            </p>
          )}
          <ApplePayPanel statusInicial={status} url={`${origem}/api/captura`} />
        </CardContent>
      </Card>

      <Card>
        <CardHeader>
          <CardTitle>2. Automação no iPhone</CardTitle>
        </CardHeader>
        <CardContent className="flex flex-col gap-4 text-sm">
          <p className="text-muted-foreground">Os nomes podem mudar um pouco conforme a versão do iOS.</p>
          <ol className="flex list-decimal flex-col gap-2.5 pl-5 marker:font-semibold marker:text-primary">
            <li>
              No app <b>Atalhos</b>, abra <b>Automação</b>, toque em <b>+</b> e escolha <b>Transação</b> (ou{" "}
              <b>Carteira</b>).
            </li>
            <li>
              Marque os cartões, escolha <b>Executar Imediatamente</b>, toque em <b>Seguinte</b> e crie uma automação em
              branco.
            </li>
            <li>
              Adicione a ação <b>Obter Conteúdo de URL</b>, cole a <b>URL</b> daqui de cima e abra as opções dela.
            </li>
            <li>
              Em <b>Método</b>, escolha <b>POST</b>. Em <b>Cabeçalhos</b>, adicione <Codigo>Authorization</Codigo> e cole
              o valor copiado daqui de cima.
            </li>
            <li>
              Em <b>Corpo do Pedido</b>, escolha <b>JSON</b> e adicione três campos de texto. Em cada um, insira{" "}
              <b>Entrada do Atalho</b> e toque nela pra escolher o dado:
              <ul className="mt-2 flex flex-col gap-1.5">
                <li>
                  <Codigo>valor</Codigo> com o valor da compra
                </li>
                <li>
                  <Codigo>loja</Codigo> com o comerciante
                </li>
                <li>
                  <Codigo>cartao</Codigo> com o cartão
                </li>
              </ul>
            </li>
            <li>
              Adicione a ação <b>Mostrar Notificação</b> com o <b>Conteúdo do URL</b>. É nela que aparece o que foi
              lançado, ou o motivo de não ter entrado.
            </li>
          </ol>
          <p className="text-muted-foreground">
            Pra testar sem comprar nada, toque em ▶ na automação. Se aparecer &quot;Financ conectado, mas a compra veio
            sem valor&quot;, a URL e a chave estão certas.
          </p>
        </CardContent>
      </Card>

      <Card>
        <CardHeader>
          <CardTitle>Bom saber</CardTitle>
        </CardHeader>
        <CardContent>
          <ul className="flex list-disc flex-col gap-2.5 pl-5 text-sm marker:text-primary">
            <li>
              <b>Cartão:</b> a compra vai pra fatura do cartão que tiver o mesmo nome da Carteira.{" "}
              {cartoes.length > 0
                ? `No Financ você tem: ${cartoes.map((c) => c.nome).join(", ")}.`
                : "Você ainda não cadastrou nenhum cartão no Financ."}{" "}
              Se a notificação disser &quot;sem cartão de crédito&quot; numa compra no crédito, crie uma automação só
              pra esse cartão e, em <Codigo>cartao</Codigo>, digite o nome igual ao do Financ.
            </li>
            <li>
              <b>Categoria:</b> vem do nome da loja, pelas mesmas palavras-chave do WhatsApp. O que não for reconhecido
              vai pra Outros; adicione o nome da loja em Categorias pra acertar as próximas.
            </li>
            <li>
              <b>Parcelado:</b> a compra entra à vista, com o valor que o iPhone informar. Se foi parcelada, exclua e
              lance de novo com as parcelas.
            </li>
            <li>
              <b>Não entram:</b> cartão físico na maquininha e compra online digitando o número do cartão. Essas continue
              lançando pelo WhatsApp ou pelo app.
            </li>
          </ul>
        </CardContent>
      </Card>
    </PageContainer>
  );
}

function Codigo({ children }: { children: React.ReactNode }) {
  return <code className="rounded bg-muted px-1.5 py-0.5 font-mono text-[0.85em]">{children}</code>;
}
