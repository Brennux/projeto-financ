import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../auth/auth_controller.dart';
import '../ui/categoria_visual.dart';
import '../ui/formatos.dart';
import '../ui/tema.dart';
import 'visual.dart';

/// Linha de um lancamento (painel, extrato, cartao, busca).
class TransacaoTile extends StatelessWidget {
  const TransacaoTile({super.key, required this.transacao, this.categoria, this.onTap, this.mostrarData = false});

  final Transacao transacao;
  final Categoria? categoria;
  final VoidCallback? onTap;
  final bool mostrarData;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final t = transacao;
    final cor = corDaChave(categoria?.cor, Theme.of(context).brightness);
    final detalhes = [
      if (mostrarData) dataCurtaSemAno(t.data),
      t.categoria,
      if (t.parcelaNumero != null && t.parcelaTotal != null) '${t.parcelaNumero}/${t.parcelaTotal}',
      if (t.cartaoNome != null) t.cartaoNome!,
      // Quem lançou só interessa quando foi outra pessoa da casa.
      if (t.autorNome != null && t.autorNome != AppScope.lerAuth(context).usuario?.nome) primeiroNome(t.autorNome!),
    ].join(' · ');
    final receita = t.tipo == Tipo.receita;

    return Pressionavel(
      onTap: onTap,
      escala: 0.98,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                IconeCategoria(icone: iconeDaChave(categoria?.icone), cor: cor),
                if (t.origem == 'whatsapp')
                  Positioned(
                    right: -3,
                    bottom: -3,
                    child: Container(
                      padding: const EdgeInsets.all(2.5),
                      decoration: BoxDecoration(color: cores.card, shape: BoxShape.circle),
                      child: const Icon(Icons.chat_rounded, size: 11, color: Color(0xFF25D366)),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.titulo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    detalhes,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: cores.textoMudo),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              '${receita ? '+' : '−'} ${valorVisivel(context, t.valor)}',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 14.5,
                color: receita ? cores.receita : cores.texto,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Botao redondo so com icone (cabecalhos).
class BotaoIcone extends StatelessWidget {
  const BotaoIcone({super.key, required this.icone, required this.onTap, this.dica, this.tamanho = 42});

  final IconData icone;
  final VoidCallback? onTap;
  final String? dica;
  final double tamanho;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final botao = Pressionavel(
      onTap: onTap,
      escala: 0.88,
      child: Container(
        width: tamanho,
        height: tamanho,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: cores.card.withValues(alpha: cores.escuro ? 0.6 : 0.9),
          border: Border.all(color: cores.borda),
        ),
        child: Icon(icone, size: tamanho * 0.48, color: onTap == null ? cores.textoMudo : cores.texto),
      ),
    );
    return dica == null ? botao : Semantics(button: true, label: dica, child: Tooltip(message: dica!, child: botao));
  }
}

/// Cabecalho das telas internas: voltar + titulo + acoes.
class CabecalhoTela extends StatelessWidget {
  const CabecalhoTela({super.key, required this.titulo, this.subtitulo, this.acoes = const [], this.voltar = true});

  final String titulo;
  final String? subtitulo;
  final List<Widget> acoes;
  final bool voltar;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final podeVoltar = voltar && Navigator.of(context).canPop();
    return Padding(
      padding: EdgeInsets.fromLTRB(Espaco.margem, MediaQuery.of(context).padding.top + 12, Espaco.margem, 0),
      child: Row(
        children: [
          if (podeVoltar) ...[
            BotaoIcone(
              icone: Icons.arrow_back_rounded,
              dica: 'Voltar',
              onTap: () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.8),
                ),
                if (subtitulo != null)
                  Text(subtitulo!, style: TextStyle(fontSize: 13, color: cores.textoMudo), maxLines: 2),
              ],
            ),
          ),
          for (final a in acoes) ...[const SizedBox(width: 8), a],
        ],
      ),
    );
  }
}

/// Erro de carregamento com botao de tentar de novo.
class MensagemErro extends StatelessWidget {
  const MensagemErro({super.key, required this.mensagem, required this.onTentarDeNovo});

  final String mensagem;
  final VoidCallback onTentarDeNovo;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 12),
      child: Column(
        children: [
          IconeCategoria(icone: Icons.cloud_off_rounded, cor: cores.perigo, tamanho: 60),
          const SizedBox(height: 16),
          Text(mensagem, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15)),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: onTentarDeNovo,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Tentar de novo'),
          ),
        ],
      ),
    );
  }
}

/// Lista vazia, centralizada (telas cheias).
class EstadoVazio extends StatelessWidget {
  const EstadoVazio({super.key, required this.icone, required this.mensagem, this.detalhe, this.acao});

  final IconData icone;
  final String mensagem;
  final String? detalhe;
  final Widget? acao;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      child: Column(
        children: [
          IconeCategoria(icone: icone, cor: cores.primaria, tamanho: 64),
          const SizedBox(height: 16),
          Text(mensagem, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          if (detalhe != null) ...[
            const SizedBox(height: 6),
            Text(detalhe!, textAlign: TextAlign.center, style: TextStyle(color: cores.textoMudo, fontSize: 13.5)),
          ],
          if (acao != null) ...[const SizedBox(height: 18), acao!],
        ],
      ),
    );
  }
}

/// Vazio dentro de um card.
class EstadoVazioCompacto extends StatelessWidget {
  const EstadoVazioCompacto({super.key, required this.icone, required this.mensagem});

  final IconData icone;
  final String mensagem;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Row(
      children: [
        IconeCategoria(icone: icone, cor: cores.textoMudo, tamanho: 40),
        const SizedBox(width: 12),
        Expanded(child: Text(mensagem, style: TextStyle(color: cores.textoMudo))),
      ],
    );
  }
}

/// "‹ Dezembro de 2026 ›" em pilula; arrastar pro lado tambem troca o mes.
class SeletorMes extends StatelessWidget {
  const SeletorMes({super.key, required this.mes, required this.onMudar});

  final DateTime mes;
  final ValueChanged<DateTime> onMudar;

  void _mudar(int delta) {
    HapticFeedback.selectionClick();
    onMudar(DateTime(mes.year, mes.month + delta));
  }

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final agora = DateTime.now();
    final atual = mes.year == agora.year && mes.month == agora.month;

    Widget seta(IconData icone, int delta, String dica) => Semantics(
          button: true,
          label: dica,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _mudar(delta),
            child: Padding(padding: const EdgeInsets.all(10), child: Icon(icone, size: 20, color: cores.textoMudo)),
          ),
        );

    return GestureDetector(
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v.abs() > 200) _mudar(v < 0 ? 1 : -1);
      },
      child: Container(
        decoration: BoxDecoration(
          color: cores.card.withValues(alpha: cores.escuro ? 0.55 : 0.9),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: cores.borda),
        ),
        child: Row(
          children: [
            seta(Icons.chevron_left_rounded, -1, 'Mês anterior'),
            Expanded(
              child: GestureDetector(
                onTap: atual ? null : () => onMudar(DateTime(agora.year, agora.month)),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  transitionBuilder: (filho, a) => FadeTransition(
                    opacity: a,
                    child: SlideTransition(
                      position: Tween(begin: const Offset(0, 0.3), end: Offset.zero).animate(a),
                      child: filho,
                    ),
                  ),
                  child: Row(
                    key: ValueKey(mes),
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.calendar_month_rounded, size: 16, color: cores.primaria),
                      const SizedBox(width: 8),
                      Text(mesPorExtenso(mes), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
                      if (!atual) ...[
                        const SizedBox(width: 8),
                        Text('· voltar a hoje', style: TextStyle(fontSize: 12, color: cores.primaria)),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            seta(Icons.chevron_right_rounded, 1, 'Próximo mês'),
          ],
        ),
      ),
    );
  }
}

/// Mensagem pra mostrar na tela: a do servidor quando houver, senao uma generica.
String mensagemDeErro(Object erro) =>
    erro is ApiException ? erro.mensagem : 'Algo deu errado. Tente de novo.';

/// Confirmacao padrao ("Excluir?"). Devolve true se confirmou.
Future<bool> confirmar(
  BuildContext context, {
  required String titulo,
  required String mensagem,
  String acao = 'Excluir',
  bool perigoso = true,
}) async {
  final cores = context.cores;
  final ok = await showDialog<bool>(
    context: context,
    builder: (contexto) => AlertDialog(
      title: Text(titulo),
      content: Text(mensagem),
      actions: [
        TextButton(onPressed: () => Navigator.of(contexto).pop(false), child: const Text('Cancelar')),
        FilledButton(
          style: perigoso ? FilledButton.styleFrom(backgroundColor: cores.perigo, foregroundColor: Colors.white) : null,
          onPressed: () => Navigator.of(contexto).pop(true),
          child: Text(acao),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// Folha que sobe de baixo (formularios curtos: cartao, orcamento,
/// categoria...). Cresce com o teclado e rola se precisar.
Future<T?> abrirFolha<T>(BuildContext context, {required String titulo, required Widget Function(BuildContext) corpo}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (contexto) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(contexto).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(titulo, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -0.6)),
            const SizedBox(height: 18),
            corpo(contexto),
          ],
        ),
      ),
    ),
  );
}

/// Tela interna padrao: fundo vivo suave + cabecalho + conteudo rolavel.
class TelaInterna extends StatelessWidget {
  const TelaInterna({
    super.key,
    required this.titulo,
    this.subtitulo,
    this.acoes = const [],
    required this.filhos,
    this.onRecarregar,
    this.botaoFlutuante,
  });

  final String titulo;
  final String? subtitulo;
  final List<Widget> acoes;
  final List<Widget> filhos;
  final Future<void> Function()? onRecarregar;

  /// Ex.: BotaoPrincipal "Novo cartao" fixo embaixo.
  final Widget? botaoFlutuante;

  @override
  Widget build(BuildContext context) {
    Widget lista = ListView(
      physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom + (botaoFlutuante == null ? 24 : 110)),
      children: [
        CabecalhoTela(titulo: titulo, subtitulo: subtitulo, acoes: acoes),
        Padding(
          padding: const EdgeInsets.fromLTRB(Espaco.margem, Espaco.topo, Espaco.margem, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: filhos),
        ),
      ],
    );
    if (onRecarregar != null) {
      lista = RefreshIndicator(edgeOffset: MediaQuery.of(context).padding.top, onRefresh: onRecarregar!, child: lista);
    }
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: FundoAmbiente(
        intensidade: 0.5,
        child: Stack(
          children: [
            lista,
            const FaixaStatus(),
            if (botaoFlutuante != null)
              Positioned(
                left: 20,
                right: 20,
                bottom: MediaQuery.of(context).padding.bottom + 16,
                child: botaoFlutuante!,
              ),
          ],
        ),
      ),
    );
  }
}

/// "‹ dez 2026 ›" ao lado do título do saldo; deslizar também troca o mês.
class MesCompacto extends StatelessWidget {
  const MesCompacto({super.key, required this.mes, required this.onMudar});

  final DateTime mes;
  final ValueChanged<DateTime> onMudar;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final agora = DateTime.now();
    final atual = mes.year == agora.year && mes.month == agora.month;

    Widget seta(IconData icone, int delta) => Pressionavel(
          onTap: () => onMudar(DateTime(mes.year, mes.month + delta)),
          escala: 0.85,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Icon(icone, size: 20, color: cores.textoMudo),
          ),
        );

    return GestureDetector(
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v.abs() > 200) onMudar(DateTime(mes.year, mes.month + (v < 0 ? 1 : -1)));
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          seta(Icons.chevron_left_rounded, -1),
          GestureDetector(
            onTap: atual ? null : () => onMudar(DateTime(agora.year, agora.month)),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: Text(
                mesCurto(mes, comAno: true),
                key: ValueKey(mes),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: atual ? cores.texto : cores.primaria),
              ),
            ),
          ),
          seta(Icons.chevron_right_rounded, 1),
        ],
      ),
    );
  }
}

