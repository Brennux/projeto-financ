"use client";

import { useState } from "react";
import { Check, Copy } from "lucide-react";
import { toast } from "sonner";
import { gerarMinhaChaveDeCaptura, revogarMinhaChaveDeCaptura } from "@/app/actions/captura";
import type { StatusDaChave } from "@/lib/captura/server";
import {
  AlertDialog,
  AlertDialogAction,
  AlertDialogCancel,
  AlertDialogContent,
  AlertDialogDescription,
  AlertDialogFooter,
  AlertDialogHeader,
  AlertDialogTitle,
  AlertDialogTrigger,
} from "@/components/ui/alert-dialog";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";

// Fuso fixo: o servidor (UTC) e o navegador precisam escrever o mesmo texto.
const dataHora = new Intl.DateTimeFormat("pt-BR", {
  day: "2-digit",
  month: "2-digit",
  hour: "2-digit",
  minute: "2-digit",
  timeZone: "America/Sao_Paulo",
});

function CampoCopiavel({ id, rotulo, valor }: { id: string; rotulo: string; valor: string }) {
  const [copiado, setCopiado] = useState(false);

  async function copiar() {
    try {
      await navigator.clipboard.writeText(valor);
      setCopiado(true);
      setTimeout(() => setCopiado(false), 2000);
    } catch {
      toast.error("Não foi possível copiar. Selecione o texto e copie manualmente.");
    }
  }

  return (
    <div className="flex flex-col gap-1.5">
      <Label htmlFor={id}>{rotulo}</Label>
      <div className="flex items-center gap-2">
        <Input id={id} readOnly value={valor} onFocus={(e) => e.currentTarget.select()} className="font-mono" />
        <Button type="button" variant="outline" onClick={copiar} aria-label={`Copiar ${rotulo}`}>
          {copiado ? <Check className="size-4" /> : <Copy className="size-4" />}
          {copiado ? "Copiado" : "Copiar"}
        </Button>
      </div>
    </div>
  );
}

interface Props {
  statusInicial: StatusDaChave | null;
  /** Endereco completo de POST /api/captura. */
  url: string;
}

export function ApplePayPanel({ statusInicial, url }: Props) {
  const [status, setStatus] = useState(statusInicial);
  const [chave, setChave] = useState<string | null>(null);
  const [pending, setPending] = useState(false);

  async function gerar() {
    setPending(true);
    try {
      const resultado = await gerarMinhaChaveDeCaptura();
      setChave(resultado.chave);
      setStatus(resultado.status);
    } catch {
      toast.error("Não foi possível gerar a chave.");
    } finally {
      setPending(false);
    }
  }

  async function revogar() {
    setPending(true);
    try {
      await revogarMinhaChaveDeCaptura();
      setChave(null);
      setStatus(null);
      toast.success("Chave revogada.");
    } catch {
      toast.error("Não foi possível revogar a chave.");
    } finally {
      setPending(false);
    }
  }

  return (
    <div className="flex flex-col gap-4">
      <CampoCopiavel id="captura-url" rotulo="URL" valor={url} />

      {chave && (
        <div className="flex flex-col gap-2">
          <CampoCopiavel id="captura-chave" rotulo="Authorization" valor={`Bearer ${chave}`} />
          <p className="text-xs text-muted-foreground">
            Copie agora: por segurança, a chave não aparece de novo depois que você sair desta página.
          </p>
        </div>
      )}

      {!status ? (
        <Button type="button" onClick={gerar} disabled={pending} className="w-fit">
          {pending ? "Gerando..." : "Gerar minha chave"}
        </Button>
      ) : (
        <div className="flex flex-wrap items-center justify-between gap-3">
          <p className="text-sm">
            Chave ativa <span className="font-mono text-muted-foreground">····{status.sufixo}</span>
            <span className="block text-xs text-muted-foreground">
              {status.ultimoUsoEm
                ? `Último aviso do iPhone: ${dataHora.format(new Date(status.ultimoUsoEm))}`
                : "Nenhum aviso do iPhone ainda."}
            </span>
          </p>
          <div className="flex flex-wrap gap-2">
            <Confirmar
              gatilho="Gerar outra"
              titulo="Gerar outra chave?"
              descricao="A chave atual para de funcionar na hora, e você precisa colar a nova na automação do iPhone."
              acao="Gerar outra"
              pending={pending}
              onConfirmar={gerar}
            />
            <Confirmar
              gatilho="Revogar"
              titulo="Revogar a chave?"
              descricao="As compras do Apple Pay deixam de entrar no Financ. As que já foram lançadas continuam."
              acao="Revogar"
              destrutivo
              pending={pending}
              onConfirmar={revogar}
            />
          </div>
        </div>
      )}
    </div>
  );
}

interface ConfirmarProps {
  gatilho: string;
  titulo: string;
  descricao: string;
  acao: string;
  destrutivo?: boolean;
  pending: boolean;
  onConfirmar: () => void;
}

function Confirmar({ gatilho, titulo, descricao, acao, destrutivo, pending, onConfirmar }: ConfirmarProps) {
  return (
    <AlertDialog>
      <AlertDialogTrigger
        render={
          <Button type="button" variant="outline" size="sm" disabled={pending}>
            {gatilho}
          </Button>
        }
      />
      <AlertDialogContent>
        <AlertDialogHeader>
          <AlertDialogTitle>{titulo}</AlertDialogTitle>
          <AlertDialogDescription>{descricao}</AlertDialogDescription>
        </AlertDialogHeader>
        <AlertDialogFooter>
          <AlertDialogCancel>Cancelar</AlertDialogCancel>
          <AlertDialogAction variant={destrutivo ? "destructive" : "default"} disabled={pending} onClick={onConfirmar}>
            {acao}
          </AlertDialogAction>
        </AlertDialogFooter>
      </AlertDialogContent>
    </AlertDialog>
  );
}
