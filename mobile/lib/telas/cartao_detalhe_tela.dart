import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../auth/auth_controller.dart';
import '../ui/categoria_visual.dart';
import '../ui/formatos.dart';
import '../ui/tema.dart';
import '../widgets/cartao_credito.dart';
import '../widgets/comuns.dart';
import '../widgets/visual.dart';
import 'cartoes_tela.dart' show abrirFormCartao;
import 'login_tela.dart' show BotaoPrincipal;

/// Fatura de um cartao (navega entre os meses), pagar, editar, arquivar.
class CartaoDetalheTela extends StatefulWidget {
  const CartaoDetalheTela({super.key, required this.cartaoId});

  final String cartaoId;

  @override
  State<CartaoDetalheTela> createState() => _CartaoDetalheTelaState();
}

enum _Acao { editar, arquivar, excluir }

class _CartaoDetalheTelaState extends State<CartaoDetalheTela> {
  DetalheCartao? _detalhe;
  Map<String, Categoria> _categorias = {};
  String? _erro;
  String? _mes;
  bool _pagando = false;

  /// Direcao da troca de fatura (anima o conteudo pro lado certo).
  int _direcao = 1;
  int _pedido = 0;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    final pedido = ++_pedido;
    final api = AppScope.api(context);
    try {
      final categorias = await api.categorias();
      var detalhe = await api.cartao(widget.cartaoId, mes: _mes);
      // Abrindo pela primeira vez com fatura fechada e não paga: mostra ela
      // (é o que o cartão na lista exibia como "a pagar"), não a que está aberta.
      final aPagar = detalhe.cartao.aPagar?.chave;
      if (_mes == null && aPagar != null && aPagar != detalhe.mesAtual) {
        _mes = aPagar;
        _direcao = -1;
        detalhe = await api.cartao(widget.cartaoId, mes: aPagar);
      }
      if (!mounted || pedido != _pedido) return;
      setState(() {
        _categorias = {for (final c in categorias) c.nome: c};
        _detalhe = detalhe;
        _erro = null;
      });
    } catch (e) {
      if (!mounted || pedido != _pedido || e is NaoAutenticadoException) return;
      setState(() => _erro = mensagemDeErro(e));
    }
  }

  void _irPara(String mes, int direcao) {
    HapticFeedback.selectionClick();
    setState(() {
      _mes = mes;
      _direcao = direcao;
    });
    _carregar();
  }

  Future<void> _alternarPaga(DetalheFatura f) async {
    final paga = f.status != StatusFatura.paga;
    setState(() => _pagando = true);
    try {
      await AppScope.api(context).marcarFaturaPaga(widget.cartaoId, f.chave, paga);
      await _carregar();
      if (mounted)
        avisar(context, paga ? 'Fatura marcada como paga' : 'Pagamento desfeito',
            icone: paga ? Icons.verified_rounded : null);
    } catch (e) {
      if (mounted) avisar(context, mensagemDeErro(e), tipo: TipoAviso.erro);
    } finally {
      if (mounted) setState(() => _pagando = false);
    }
  }

  Future<void> _acao(_Acao acao) async {
    final d = _detalhe;
    if (d == null) return;
    final api = AppScope.api(context);
    switch (acao) {
      case _Acao.editar:
        if (await abrirFormCartao(context, d.cartao)) await _carregar();
      case _Acao.arquivar:
        final arquivar = d.cartao.ativo;
        if (arquivar &&
            !await confirmar(
              context,
              titulo: 'Arquivar ${d.cartao.nome}?',
              mensagem: 'Ele some dos formulários e do bot, mas todo o histórico continua aqui.',
              acao: 'Arquivar',
              perigoso: false,
            )) {
          return;
        }
        try {
          await api.arquivarCartao(d.cartao.id, arquivar);
          await _carregar();
          if (mounted) avisar(context, arquivar ? 'Cartão arquivado' : 'Cartão reativado');
        } catch (e) {
          if (mounted) avisar(context, mensagemDeErro(e), tipo: TipoAviso.erro);
        }
      case _Acao.excluir:
        if (!await confirmar(
          context,
          titulo: 'Excluir ${d.cartao.nome}?',
          mensagem: 'O cartão não tem lançamentos, então nada se perde.',
        )) {
          return;
        }
        try {
          await api.excluirCartao(d.cartao.id);
          if (!mounted) return;
          avisar(context, 'Cartão excluído');
          Navigator.of(context).pop();
        } catch (e) {
          if (mounted) avisar(context, mensagemDeErro(e), tipo: TipoAviso.erro);
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _detalhe;
    final cores = context.cores;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: FundoAmbiente(
        intensidade: 0.6,
        child: Stack(children: [
          RefreshIndicator(
            edgeOffset: MediaQuery.of(context).padding.top,
            onRefresh: _carregar,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
              padding: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom + 32),
              children: [
                CabecalhoTela(
                  titulo: d?.cartao.nome ?? 'Cartão',
                  subtitulo: d != null && !d.cartao.ativo ? 'Arquivado' : null,
                  acoes: [
                    if (d != null)
                      PopupMenuButton<_Acao>(
                        tooltip: 'Opções',
                        onSelected: _acao,
                        itemBuilder: (_) => [
                          const PopupMenuItem(value: _Acao.editar, child: _ItemMenu(Icons.edit_rounded, 'Editar')),
                          PopupMenuItem(
                            value: _Acao.arquivar,
                            child: d.cartao.ativo
                                ? const _ItemMenu(Icons.inventory_2_rounded, 'Arquivar')
                                : const _ItemMenu(Icons.unarchive_rounded, 'Reativar'),
                          ),
                          if (!d.temLancamentos)
                            PopupMenuItem(
                              value: _Acao.excluir,
                              child: _ItemMenu(Icons.delete_rounded, 'Excluir', cor: cores.perigo),
                            ),
                        ],
                        child: const IgnorePointer(child: BotaoIcone(icone: Icons.more_horiz_rounded, onTap: null)),
                      ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: d == null
                      ? (_erro != null
                          ? MensagemErro(mensagem: _erro!, onTentarDeNovo: _carregar)
                          : const Column(children: [
                              AspectRatio(aspectRatio: proporcaoCartao, child: Esqueleto(raio: 22)),
                              SizedBox(height: 18),
                              Esqueleto(altura: 140, raio: 24),
                            ]))
                      : _conteudo(d),
                ),
              ],
            ),
          ),
          const FaixaStatus(),
        ]),
      ),
    );
  }

  Widget _conteudo(DetalheCartao d) {
    final cores = context.cores;
    final f = d.fatura;
    final c = d.cartao;
    final usado = c.limite == null || c.limite == 0 ? null : (c.limiteUsado / c.limite!).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Hero(
          tag: 'cartao-${c.id}',
          child: CartaoCredito(
            nome: c.nome,
            cor: c.cor,
            arquivado: !c.ativo,
            rotuloDestaque: 'Fatura de ${mesPorExtensoCurto(f.mes)}',
            destaque: ValorMonetario(
              valor: f.total,
              estilo:
                  const TextStyle(fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: -1, color: Colors.white),
            ),
            rodape: 'vence ${dataCurta(f.vencimento)}',
            selo: SeloFatura(status: f.status),
          ),
        ),
        const SizedBox(height: 18),
        // Navegacao entre faturas.
        Container(
          decoration: BoxDecoration(
            color: cores.card.withValues(alpha: cores.escuro ? 0.55 : 0.9),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: cores.borda),
          ),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Fatura anterior',
                onPressed: () => _irPara(d.anterior, -1),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: GestureDetector(
                  onTap: d.ehAtual ? null : () => _irPara(d.mesAtual, d.mesAtual.compareTo(f.chave)),
                  child: Column(
                    children: [
                      Text(mesPorExtenso(f.mes), style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text(
                        d.ehAtual ? 'fatura atual' : 'voltar à fatura atual',
                        style: TextStyle(fontSize: 11.5, color: d.ehAtual ? cores.textoMudo : cores.primaria),
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Próxima fatura',
                onPressed: () => _irPara(d.proxima, 1),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 380),
          switchInCurve: curvaSuave,
          transitionBuilder: (filho, a) => FadeTransition(
            opacity: a,
            child: SlideTransition(
              position: Tween(begin: Offset(0.08 * _direcao, 0), end: Offset.zero).animate(a),
              child: filho,
            ),
          ),
          child: Column(
            key: ValueKey(f.chave),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Painel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        _Dado(rotulo: 'Compras de', valor: '${dataCurtaSemAno(f.inicio)} a ${dataCurtaSemAno(f.fim)}'),
                        const Spacer(),
                        _Dado(rotulo: 'Fecha', valor: dataCurtaSemAno(f.fechamento), alinharFim: true),
                        const SizedBox(width: 18),
                        _Dado(rotulo: 'Vence', valor: dataCurtaSemAno(f.vencimento), alinharFim: true),
                      ],
                    ),
                    if (usado != null) ...[
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Text('Limite disponível', style: TextStyle(fontSize: 12.5, color: cores.textoMudo)),
                          const Spacer(),
                          Text(
                            '${valorVisivel(context, c.limiteDisponivel ?? 0)} de ${valorVisivel(context, c.limite!)}',
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: usado,
                          minHeight: 7,
                          color: usado >= 0.9 ? cores.perigo : cores.primaria,
                          backgroundColor: cores.mudo,
                        ),
                      ),
                    ],
                    if (f.status == StatusFatura.paga && f.pagaEm != null) ...[
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Icon(Icons.verified_rounded, size: 18, color: cores.receita),
                          const SizedBox(width: 6),
                          Text('Paga em ${dataCurta(f.pagaEm!)}',
                              style: TextStyle(color: cores.receita, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ],
                    if (f.podeMarcarPaga || f.status == StatusFatura.paga) ...[
                      const SizedBox(height: 16),
                      if (f.status == StatusFatura.paga)
                        OutlinedButton.icon(
                          onPressed: _pagando ? null : () => _alternarPaga(f),
                          icon: const Icon(Icons.undo_rounded),
                          label: const Text('Desfazer pagamento'),
                        )
                      else
                        BotaoPrincipal(
                          rotulo: 'Marcar como paga',
                          icone: Icons.check_rounded,
                          carregando: _pagando,
                          onTap: () => _alternarPaga(f),
                        ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 22),
              TituloSecao('Lançamentos (${f.lancamentos.length})'),
              if (f.lancamentos.isEmpty)
                const Painel(
                  child:
                      EstadoVazioCompacto(icone: Icons.receipt_long_rounded, mensagem: 'Nenhuma compra nesta fatura.'),
                )
              else
                Painel(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      for (var i = 0; i < f.lancamentos.length; i++)
                        Entrada(
                            indice: i,
                            child: _LinhaLancamento(
                                l: f.lancamentos[i], categoria: _categorias[f.lancamentos[i].categoria])),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ItemMenu extends StatelessWidget {
  const _ItemMenu(this.icone, this.texto, {this.cor});

  final IconData icone;
  final String texto;
  final Color? cor;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Icon(icone, size: 20, color: cor),
          const SizedBox(width: 12),
          Text(texto, style: TextStyle(color: cor)),
        ],
      );
}

class _Dado extends StatelessWidget {
  const _Dado({required this.rotulo, required this.valor, this.alinharFim = false});

  final String rotulo;
  final String valor;
  final bool alinharFim;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: alinharFim ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Sobrescrito(rotulo),
          const SizedBox(height: 4),
          Text(valor, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        ],
      );
}

class _LinhaLancamento extends StatelessWidget {
  const _LinhaLancamento({required this.l, this.categoria});

  final LancamentoFatura l;
  final Categoria? categoria;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final estorno = l.tipo == Tipo.receita;
    final detalhes = [
      dataCurtaSemAno(l.dataCompra),
      l.categoria,
      if (l.parcelaNumero != null && l.parcelaTotal != null) 'parcela ${l.parcelaNumero}/${l.parcelaTotal}',
      if (l.autorNome != null) primeiroNome(l.autorNome!),
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      child: Row(
        children: [
          IconeCategoria(
            icone: iconeDaChave(categoria?.icone),
            cor: corDaChave(categoria?.cor, Theme.of(context).brightness),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.titulo,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(detalhes,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: cores.textoMudo)),
              ],
            ),
          ),
          Text(
            '${estorno ? '+' : ''}${valorVisivel(context, l.valor)}',
            style: TextStyle(fontWeight: FontWeight.w700, color: estorno ? cores.receita : cores.texto),
          ),
        ],
      ),
    );
  }
}
