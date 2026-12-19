"use client";

import { useEffect, useRef, useState } from "react";
import { usePathname, useRouter, useSearchParams } from "next/navigation";
import { CalendarDays, ChevronDown, ChevronLeft, ChevronRight } from "lucide-react";
import { startNavigationProgress } from "@/components/layout/NavigationProgress";
import { Popover, PopoverContent, PopoverTrigger } from "@/components/ui/popover";
import {
  MESES_CURTOS,
  chaveDoMes,
  mesAtualNoApp,
  partesDaChave,
  rotuloMes,
  somarMeses,
  type ChaveMes,
} from "@/lib/periodo/mes";
import { cn } from "@/lib/utils";

interface Props {
  /** Mes exibido, "yyyy-MM" -- texto, nunca Date (ver lib/periodo/mes.ts). */
  mes: ChaveMes;
}

const botaoSeta =
  "grid size-7 shrink-0 cursor-pointer place-items-center rounded-full text-muted-foreground transition-colors duration-150 outline-none hover:bg-accent hover:text-foreground focus-visible:ring-4 focus-visible:ring-ring/20 disabled:pointer-events-none disabled:opacity-40";

/**
 * Filtro de mes do dashboard: ‹ Dezembro de 2026 › numa pilula so; o nome do
 * mes abre um seletor com troca de ano e grade dos 12 meses.
 */
export function PeriodPicker({ mes }: Props) {
  const router = useRouter();
  const pathname = usePathname();
  const searchParams = useSearchParams();
  const mesAtual = mesAtualNoApp();

  // Mostra o mes clicado na hora, sem esperar o servidor responder -- e
  // cliques rapidos em "proximo" somam a partir do ultimo, nao do que esta
  // na URL. Quando a pagina nova chega, a prop manda de novo.
  const [mesExibido, setMesExibido] = useState(mes);
  const [mesDaProp, setMesDaProp] = useState(mes);
  if (mes !== mesDaProp) {
    setMesDaProp(mes);
    setMesExibido(mes);
  }

  // Ultimo destino pedido, lido na hora do clique: dois cliques seguidos
  // antes do React redesenhar ainda somam dois meses.
  const ultimoDestino = useRef(mes);
  useEffect(() => {
    ultimoDestino.current = mes;
  }, [mes]);

  const [aberto, setAberto] = useState(false);
  const [anoVisivel, setAnoVisivel] = useState(() => partesDaChave(mes).ano);

  function avancar(meses: number) {
    irPara(somarMeses(ultimoDestino.current, meses));
  }

  function irPara(destino: ChaveMes) {
    setAberto(false);
    if (destino === ultimoDestino.current) return;
    ultimoDestino.current = destino;
    setMesExibido(destino);
    const params = new URLSearchParams(searchParams.toString());
    params.set("mes", destino);
    startNavigationProgress();
    router.push(`${pathname}?${params.toString()}`);
  }

  function aoAbrir(abrir: boolean) {
    if (abrir) setAnoVisivel(partesDaChave(mesExibido).ano);
    setAberto(abrir);
  }

  const selecionado = partesDaChave(mesExibido);
  const hoje = partesDaChave(mesAtual);

  return (
    <div className="inline-flex items-center gap-0.5 rounded-full border border-input bg-background/55 p-0.5 shadow-field dark:bg-background/45">
      <button type="button" className={botaoSeta} aria-label="Mês anterior" onClick={() => avancar(-1)}>
        <ChevronLeft className="size-4" />
      </button>

      <Popover open={aberto} onOpenChange={aoAbrir}>
        <PopoverTrigger
          className="group inline-flex h-7 min-w-44 cursor-pointer items-center justify-center gap-2 rounded-full px-3 text-sm font-medium transition-colors duration-150 outline-none select-none hover:bg-accent focus-visible:ring-4 focus-visible:ring-ring/20 data-popup-open:bg-accent"
          aria-label={`Escolher mês (atual: ${rotuloMes(mesExibido)})`}
        >
          <CalendarDays className="size-3.5 text-muted-foreground" />
          <span
            key={mesExibido}
            className="animate-in tabular-nums duration-300 fade-in-0 slide-in-from-bottom-1"
          >
            {rotuloMes(mesExibido)}
          </span>
          <ChevronDown className="size-3.5 text-muted-foreground transition-transform duration-300 ease-[cubic-bezier(0.22,1,0.36,1)] group-data-popup-open:rotate-180" />
        </PopoverTrigger>

        <PopoverContent className="w-72">
          <div className="mb-3 flex items-center justify-between">
            <button type="button" className={botaoSeta} aria-label="Ano anterior" onClick={() => setAnoVisivel((a) => a - 1)}>
              <ChevronLeft className="size-4" />
            </button>
            <span key={anoVisivel} className="animate-in text-sm font-semibold tabular-nums duration-200 fade-in-0">
              {anoVisivel}
            </span>
            <button type="button" className={botaoSeta} aria-label="Próximo ano" onClick={() => setAnoVisivel((a) => a + 1)}>
              <ChevronRight className="size-4" />
            </button>
          </div>

          <div className="grid grid-cols-3 gap-1.5" role="group" aria-label={`Meses de ${anoVisivel}`}>
            {MESES_CURTOS.map((nome, i) => {
              const chave = chaveDoMes(anoVisivel, i + 1);
              const ativo = selecionado.ano === anoVisivel && selecionado.mes === i + 1;
              const ehHoje = hoje.ano === anoVisivel && hoje.mes === i + 1;
              return (
                <button
                  key={chave}
                  type="button"
                  onClick={() => irPara(chave)}
                  aria-pressed={ativo}
                  aria-current={ehHoje ? "date" : undefined}
                  aria-label={rotuloMes(chave)}
                  className={cn(
                    "relative h-9 cursor-pointer rounded-lg text-sm transition-colors duration-150 outline-none focus-visible:ring-4 focus-visible:ring-ring/20",
                    ativo
                      ? "bg-primary font-medium text-primary-foreground shadow-sm"
                      : "text-foreground/85 hover:bg-accent hover:text-foreground",
                  )}
                >
                  {nome}
                  {ehHoje && (
                    <span
                      aria-hidden
                      className={cn(
                        "absolute bottom-1 left-1/2 size-1 -translate-x-1/2 rounded-full",
                        ativo ? "bg-primary-foreground" : "bg-primary",
                      )}
                    />
                  )}
                </button>
              );
            })}
          </div>

          <div className="mt-3 flex items-center justify-between border-t border-border/60 pt-3">
            <span className="flex items-center gap-1.5 text-xs text-muted-foreground">
              <span aria-hidden className="size-1 rounded-full bg-primary" /> mês atual
            </span>
            <button
              type="button"
              onClick={() => irPara(mesAtual)}
              disabled={mesExibido === mesAtual}
              className="cursor-pointer rounded-full px-3 py-1 text-xs font-medium text-primary transition-colors duration-150 outline-none hover:bg-primary/10 focus-visible:ring-4 focus-visible:ring-ring/20 disabled:cursor-default disabled:text-muted-foreground disabled:hover:bg-transparent"
            >
              Ir para o mês atual
            </button>
          </div>
        </PopoverContent>
      </Popover>

      <button type="button" className={botaoSeta} aria-label="Próximo mês" onClick={() => avancar(1)}>
        <ChevronRight className="size-4" />
      </button>
    </div>
  );
}
