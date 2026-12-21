import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../auth/auth_controller.dart';
import '../ui/categoria_visual.dart';
import '../ui/formatos.dart';
import '../ui/preferencias.dart';
import '../ui/tema.dart';
import '../widgets/comuns.dart';
import '../widgets/visual.dart';
import 'orcamentos_tela.dart';

/// Graficos do mes: gastos por categoria, tendencia e orcamentos.
class AnalisesTela extends StatefulWidget {
  const AnalisesTela({super.key, required this.mes, required this.versao, required this.onMudarMes});

  final DateTime mes;
  final int versao;
  final ValueChanged<DateTime> onMudarMes;

  @override
  State<AnalisesTela> createState() => _AnalisesTelaState();
}

class _AnalisesTelaState extends State<AnalisesTela> {
  DadosPainel? _painel;
  Map<String, Categoria> _categorias = {};
  String? _erro;
  bool _carregando = true;
  int _pedido = 0;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void didUpdateWidget(AnalisesTela anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.mes != widget.mes || anterior.versao != widget.versao) _carregar();
  }

  Future<void> _carregar() async {
    final pedido = ++_pedido;
    final api = AppScope.api(context);
    try {
      final categorias = await api.categorias();
      final painel = await api.painel(widget.mes);
      if (!mounted || pedido != _pedido) return;
      setState(() {
        _categorias = {for (final c in categorias) c.nome: c};
        _painel = painel;
        _erro = null;
        _carregando = false;
      });
    } catch (e) {
      if (!mounted || pedido != _pedido || e is NaoAutenticadoException) return;
      setState(() {
        _erro = mensagemDeErro(e);
        _carregando = false;
      });
    }
  }

  Future<void> _abrirOrcamentos() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => OrcamentosTela(mes: widget.mes)));
    if (mounted) _carregar();
  }

  @override
  Widget build(BuildContext context) {
    final painel = _painel;
    return RefreshIndicator(
      edgeOffset: MediaQuery.of(context).padding.top,
      onRefresh: _carregar,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        padding: const EdgeInsets.only(bottom: 130),
        children: [
          CabecalhoTela(
            titulo: 'Análises',
            voltar: false,
            acoes: [MesCompacto(mes: widget.mes, onMudar: widget.onMudarMes)],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(Espaco.margem, Espaco.topo, Espaco.margem, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_erro != null && painel == null)
                  MensagemErro(mensagem: _erro!, onTentarDeNovo: _carregar)
                else if (_carregando && painel == null)
                  const Column(children: [
                    Esqueleto(altura: 320, raio: 24),
                    SizedBox(height: 16),
                    Esqueleto(altura: 220, raio: 24),
                  ])
                else if (painel != null) ...[
                  Entrada(
                    child: _Rosca(itens: painel.despesasPorCategoria, categorias: _categorias, total: painel.resumo.despesas),
                  ),
                  const SizedBox(height: Espaco.secao),
                  if (painel.tendencia.isNotEmpty) ...[
                    const Entrada(indice: 1, child: TituloSecao('Últimos meses')),
                    Entrada(indice: 1, child: _Tendencia(pontos: painel.tendencia)),
                    const SizedBox(height: Espaco.secao),
                  ],
                  Entrada(
                    indice: 2,
                    child: TituloSecao('Orçamentos', acao: 'Gerenciar', onAcao: _abrirOrcamentos),
                  ),
                  Entrada(
                    indice: 2,
                    child: painel.orcamentos.isEmpty
                        ? Painel(
                            onTap: _abrirOrcamentos,
                            child: const EstadoVazioCompacto(
                              icone: Icons.savings_rounded,
                              mensagem: 'Defina limites por categoria e acompanhe aqui.',
                            ),
                          )
                        : Painel(
                            child: Column(
                              children: [
                                for (final o in painel.orcamentos)
                                  LinhaOrcamento(orcamento: o, categoria: _categorias[o.categoria]),
                              ],
                            ),
                          ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ rosca

class _Rosca extends StatefulWidget {
  const _Rosca({required this.itens, required this.categorias, required this.total});

  final List<CategoriaTotal> itens;
  final Map<String, Categoria> categorias;
  final double total;

  @override
  State<_Rosca> createState() => _RoscaState();
}

class _RoscaState extends State<_Rosca> {
  int? _selecionada;
  bool _todas = false;

  static const _visiveis = 5;

  @override
  void didUpdateWidget(_Rosca antigo) {
    super.didUpdateWidget(antigo);
    if (antigo.itens != widget.itens) _selecionada = null;
  }

  void _tocar(Offset local, Size tamanho) {
    final centro = tamanho.center(Offset.zero);
    final d = local - centro;
    final raio = tamanho.shortestSide / 2;
    if (d.distance < raio * 0.55 || d.distance > raio) {
      setState(() => _selecionada = null);
      return;
    }
    var angulo = math.atan2(d.dy, d.dx) + math.pi / 2;
    if (angulo < 0) angulo += 2 * math.pi;
    final soma = widget.itens.fold<double>(0, (s, i) => s + i.total);
    var acumulado = 0.0;
    for (var i = 0; i < widget.itens.length; i++) {
      acumulado += widget.itens[i].total / soma * 2 * math.pi;
      if (angulo <= acumulado) {
        HapticFeedback.selectionClick();
        setState(() => _selecionada = _selecionada == i ? null : i);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final brilho = Theme.of(context).brightness;
    final itens = widget.itens;
    final soma = itens.fold<double>(0, (s, i) => s + i.total);
    final coresItens = [for (final i in itens) corDaChave(widget.categorias[i.categoria]?.cor, brilho)];
    final sel = _selecionada;

    if (itens.isEmpty) {
      return const Painel(
        child: EstadoVazioCompacto(icone: Icons.donut_large_rounded, mensagem: 'Nenhuma despesa neste mês.'),
      );
    }

    return Painel(
      child: Column(
        children: [
          const Align(alignment: Alignment.centerLeft, child: Sobrescrito('Gastos por categoria')),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, r) {
              final lado = math.min(r.maxWidth, 210.0);
              return GestureDetector(
                onTapUp: (d) => _tocar(d.localPosition, Size(lado, lado)),
                child: SizedBox(
                  width: lado,
                  height: lado,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 1300),
                    curve: curvaSuave,
                    builder: (context, t, _) => CustomPaint(
                      painter: _PintorRosca(
                        valores: [for (final i in itens) i.total],
                        cores: coresItens,
                        progresso: t,
                        selecionada: sel,
                        fundo: cores.mudo,
                      ),
                      child: Center(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          child: Column(
                            key: ValueKey(sel),
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                sel == null ? 'Total gasto' : itens[sel].categoria,
                                style: TextStyle(fontSize: 12.5, color: cores.textoMudo),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              ValorMonetario(
                                valor: sel == null ? widget.total : itens[sel].total,
                                estilo: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.8),
                              ),
                              if (sel != null)
                                Text(
                                  '${(itens[sel].total / soma * 100).toStringAsFixed(1).replaceAll('.', ',')}%',
                                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: coresItens[sel]),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 20),
          for (var i = 0; i < itens.length; i++)
            if (_todas || i < _visiveis || sel == i)
              Pressionavel(
                onTap: () => setState(() => _selecionada = _selecionada == i ? null : i),
                escala: 0.98,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 200),
                  opacity: sel == null || sel == i ? 1 : 0.4,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(color: coresItens[i], shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(itens[i].categoria,
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w500)),
                        ),
                        SizedBox(
                          width: 44,
                          child: Text(
                            '${(itens[i].total / soma * 100).round()}%',
                            textAlign: TextAlign.right,
                            style: TextStyle(fontSize: 13, color: cores.textoMudo),
                          ),
                        ),
                        SizedBox(
                          width: 108,
                          child: Text(
                            valorVisivel(context, itens[i].total),
                            textAlign: TextAlign.right,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          if (itens.length > _visiveis)
            Pressionavel(
              onTap: () => setState(() => _todas = !_todas),
              child: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _todas ? 'Mostrar menos' : 'Ver todas (${itens.length})',
                      style: TextStyle(color: cores.primaria, fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                    Icon(_todas ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 18, color: cores.primaria),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PintorRosca extends CustomPainter {
  _PintorRosca({
    required this.valores,
    required this.cores,
    required this.progresso,
    required this.selecionada,
    required this.fundo,
  });

  final List<double> valores;
  final List<Color> cores;
  final double progresso;
  final int? selecionada;
  final Color fundo;

  @override
  void paint(Canvas canvas, Size size) {
    final soma = valores.fold<double>(0, (s, v) => s + v);
    final raio = size.shortestSide / 2;
    const espessura = 26.0;
    final centro = size.center(Offset.zero);
    final retangulo = Rect.fromCircle(center: centro, radius: raio - espessura / 2 - 6);

    canvas.drawArc(
      retangulo,
      0,
      2 * math.pi,
      false,
      Paint()
        ..color = fundo.withValues(alpha: 0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = espessura,
    );

    var inicio = -math.pi / 2;
    final totalVarrido = 2 * math.pi * progresso;
    final varios = valores.where((v) => v > 0).length > 1;
    // Folga entre fatias: ~3px no traço, em radianos.
    final folga = varios ? 3 / retangulo.width * 2 : 0.0;
    for (var i = 0; i < valores.length; i++) {
      final varrido = valores[i] / soma * totalVarrido;
      if (varrido <= 0) continue;
      final destaque = selecionada == i;
      final largura = destaque ? espessura + 8 : espessura;
      // A ponta arredondada avança meia espessura além do arco; desconta isso
      // pra fatia não invadir a vizinha. Fatia pequena demais fica com ponta reta.
      final ponta = varios ? (largura / 2) / (retangulo.width / 2) : 0.0;
      final arcoRedondo = varrido - 2 * (folga + ponta);
      final redonda = !varios || arcoRedondo > 0.02;
      final pincel = Paint()
        ..color = selecionada != null && !destaque ? cores[i].withValues(alpha: 0.35) : cores[i]
        ..style = PaintingStyle.stroke
        ..strokeCap = redonda ? StrokeCap.round : StrokeCap.butt
        ..strokeWidth = largura;
      final recuo = redonda ? folga + ponta : folga;
      final arco = math.max(0.004, varrido - 2 * recuo);
      canvas.drawArc(retangulo, inicio + recuo, arco, false, pincel);
      inicio += varrido;
    }
  }

  @override
  bool shouldRepaint(_PintorRosca antigo) =>
      antigo.progresso != progresso || antigo.selecionada != selecionada || antigo.valores != valores;
}

// -------------------------------------------------------------- tendencia

class _Tendencia extends StatefulWidget {
  const _Tendencia({required this.pontos});

  final List<PontoTendencia> pontos;

  @override
  State<_Tendencia> createState() => _TendenciaState();
}

class _TendenciaState extends State<_Tendencia> {
  int? _selecionado;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final pontos = widget.pontos;
    final maior = pontos.fold<double>(1, (m, p) => math.max(m, math.max(p.receitas, p.despesas)));
    final sel = _selecionado ?? pontos.length - 1;
    final p = pontos[sel];
    final esconder = PreferenciasScope.de(context).esconderValores;

    return Painel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Sobrescrito(p.mes)),
              _Legenda(cor: cores.receita, texto: 'Entradas'),
              const SizedBox(width: 12),
              _Legenda(cor: cores.despesa, texto: 'Saídas'),
            ],
          ),
          const SizedBox(height: 8),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: Row(
              key: ValueKey(sel),
              children: [
                // Valores grandes nao cabem lado a lado em telas estreitas (iPhone):
                // encolhem juntos em vez de empurrar o saldo pra fora.
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      children: [
                        Text('+${valorVisivel(context, p.receitas)}',
                            style: TextStyle(color: cores.receita, fontWeight: FontWeight.w700, fontSize: 16)),
                        const SizedBox(width: 14),
                        Text('−${valorVisivel(context, p.despesas)}',
                            style: TextStyle(color: cores.despesa, fontWeight: FontWeight.w700, fontSize: 16)),
                      ],
                    ),
                  ),
                ),
                if (!esconder) ...[
                  const SizedBox(width: 12),
                  Text(
                    'saldo ${moedaCompacta(p.receitas - p.despesas)}',
                    style: TextStyle(color: cores.textoMudo, fontSize: 12.5),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 150,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < pontos.length; i++)
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _selecionado = i);
                      },
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Expanded(
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              decoration: BoxDecoration(
                                color: i == sel ? cores.primaria.withValues(alpha: 0.1) : Colors.transparent,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              padding: const EdgeInsets.only(top: 6, bottom: 4),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  _Barra(fracao: pontos[i].receitas / maior, cor: cores.receita, atraso: i),
                                  const SizedBox(width: 3),
                                  _Barra(fracao: pontos[i].despesas / maior, cor: cores.despesa, atraso: i),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            pontos[i].mes,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: i == sel ? FontWeight.w700 : FontWeight.w500,
                              color: i == sel ? cores.texto : cores.textoMudo,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Barra extends StatelessWidget {
  const _Barra({required this.fracao, required this.cor, required this.atraso});

  final double fracao;
  final Color cor;
  final int atraso;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, r) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: fracao),
        duration: Duration(milliseconds: 900 + atraso * 60),
        curve: curvaSuave,
        builder: (context, f, _) => Container(
          width: 9,
          height: math.max(3, f * r.maxHeight),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(99),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [cor, cor.withValues(alpha: 0.55)],
            ),
          ),
        ),
      ),
    );
  }
}

class _Legenda extends StatelessWidget {
  const _Legenda({required this.cor, required this.texto});

  final Color cor;
  final String texto;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(color: cor, shape: BoxShape.circle)),
          const SizedBox(width: 5),
          Text(texto, style: TextStyle(fontSize: 11.5, color: context.cores.textoMudo)),
        ],
      );
}

// -------------------------------------------------------------- orcamento

/// Linha de orcamento com a barra enchendo (grow-x do site).
class LinhaOrcamento extends StatelessWidget {
  const LinhaOrcamento({super.key, required this.orcamento, this.categoria, this.onTap});

  final Orcamento orcamento;
  final Categoria? categoria;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final cor = switch (orcamento.status) {
      StatusOrcamento.critical => cores.perigo,
      StatusOrcamento.warning => cores.alerta,
      StatusOrcamento.good => cores.receita,
    };
    final restante = orcamento.limite - orcamento.gasto;

    return Pressionavel(
      onTap: onTap,
      escala: 0.98,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            IconeCategoria(
              icone: iconeDaChave(categoria?.icone),
              cor: corDaChave(categoria?.cor, Theme.of(context).brightness),
              tamanho: 38,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(orcamento.categoria,
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                      ),
                      Text(
                        '${(orcamento.percentual * 100).round()}%',
                        style: TextStyle(fontWeight: FontWeight.w700, color: cor, fontSize: 13),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: orcamento.percentual.clamp(0, 1).toDouble()),
                    duration: const Duration(milliseconds: 1100),
                    curve: curvaSuave,
                    builder: (context, v, _) => ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: v,
                        minHeight: 7,
                        color: cor,
                        backgroundColor: cor.withValues(alpha: 0.13),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    restante >= 0
                        ? '${valorVisivel(context, orcamento.gasto)} de ${valorVisivel(context, orcamento.limite)} · restam ${valorVisivel(context, restante)}'
                        : 'Passou ${valorVisivel(context, -restante)} do limite de ${valorVisivel(context, orcamento.limite)}',
                    style: TextStyle(fontSize: 12, color: restante >= 0 ? cores.textoMudo : cores.perigo),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
