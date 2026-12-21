import 'dart:math' as math;
import 'dart:ui' as ui;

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
import 'analises_tela.dart' show LinhaOrcamento;
import 'login_tela.dart';

/// Orcamentos (espelha settings/budgets + BudgetsManager e o velocimetro
/// BudgetGaugeCard do site): limite mensal de gasto por categoria.
class OrcamentosTela extends StatefulWidget {
  const OrcamentosTela({super.key, required this.mes});

  final DateTime mes;

  @override
  State<OrcamentosTela> createState() => _OrcamentosTelaState();
}

const _valorMaximo = 1000000.0;

class _OrcamentosTelaState extends State<OrcamentosTela> {
  late DateTime _mes = DateTime(widget.mes.year, widget.mes.month);
  OrcamentosDoMes? _dados;
  Map<String, Categoria> _categorias = {};
  String? _erro;
  bool _carregando = true;
  int _pedido = 0;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    final pedido = ++_pedido;
    final api = AppScope.api(context);
    if (!_carregando) setState(() => _carregando = true);
    try {
      final categorias = await api.categorias();
      final dados = await api.orcamentos(_mes);
      if (!mounted || pedido != _pedido) return;
      setState(() {
        _categorias = {for (final c in categorias) c.nome: c};
        _dados = dados;
        _erro = null;
        _carregando = false;
      });
    } catch (e) {
      if (!mounted || pedido != _pedido || e is NaoAutenticadoException) return;
      final mensagem = mensagemDeErro(e);
      setState(() {
        _erro = mensagem;
        _carregando = false;
      });
      if (_dados != null) avisar(context, mensagem, tipo: TipoAviso.erro);
    }
  }

  void _mudarMes(DateTime mes) {
    setState(() => _mes = mes);
    _carregar();
  }

  Future<void> _abrirFormulario({Orcamento? orcamento, String? categoria}) async {
    final dados = _dados;
    if (dados == null) return;
    final resultado = await abrirFolha<String>(
      context,
      titulo: orcamento == null ? 'Definir orçamento' : 'Editar orçamento',
      corpo: (_) => _FormOrcamento(
        orcamento: orcamento,
        disponiveis: dados.categoriasSemOrcamento,
        inicial: categoria,
        categorias: _categorias,
        mes: _mes,
        onExcluir: orcamento == null ? null : () => _excluir(orcamento),
      ),
    );
    if (resultado == null || !mounted) return;
    if (resultado.isNotEmpty) avisar(context, resultado);
    _carregar();
  }

  Future<bool> _excluir(Orcamento o) async {
    final ok = await confirmar(
      context,
      titulo: 'Excluir orçamento?',
      mensagem: 'O limite de ${moeda(o.limite)} para ${o.categoria} será removido de todos os meses.',
    );
    if (!ok || !mounted) return false;
    final api = AppScope.api(context);
    try {
      await api.excluirOrcamento(o.id);
      if (mounted) avisar(context, 'Orçamento excluído.', icone: Icons.delete_rounded);
      return true;
    } catch (e) {
      if (mounted) avisar(context, mensagemDeErro(e), tipo: TipoAviso.erro);
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final dados = _dados;
    final cores = context.cores;
    final podeCriar = dados != null && dados.categoriasSemOrcamento.isNotEmpty;

    return TelaInterna(
      titulo: 'Orçamentos',
      acoes: [MesCompacto(mes: _mes, onMudar: _mudarMes)],
      onRecarregar: _carregar,
      botaoFlutuante: podeCriar
          ? BotaoPrincipal(rotulo: 'Novo orçamento', icone: Icons.add_rounded, onTap: () => _abrirFormulario())
          : null,
      filhos: [
        if (dados == null && _erro != null)
          MensagemErro(mensagem: _erro!, onTentarDeNovo: _carregar)
        else if (dados == null) ...[
          const Esqueleto(altura: 380, raio: 24),
          const SizedBox(height: Espaco.secao),
          const Esqueleto(altura: 18, largura: 180),
          const SizedBox(height: 12),
          const Esqueleto(altura: 240, raio: 24),
        ] else
          AnimatedOpacity(
            duration: const Duration(milliseconds: 220),
            opacity: _carregando ? 0.55 : 1,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Entrada(child: _Medidor(key: ValueKey(_mes), total: dados.total, mes: _mes)),
                const SizedBox(height: Espaco.secao),
                Entrada(
                  indice: 1,
                  child: TituloSecao(
                    dados.orcamentos.isEmpty
                        ? 'Limites por categoria'
                        : '${dados.orcamentos.length} ${dados.orcamentos.length == 1 ? 'limite' : 'limites'} por categoria',
                  ),
                ),
                Entrada(
                  indice: 1,
                  child: dados.orcamentos.isEmpty
                      ? Painel(
                          child: EstadoVazio(
                            icone: Icons.savings_rounded,
                            mensagem: 'Nenhum orçamento definido ainda',
                            detalhe: 'Escolha uma categoria de despesa e defina quanto quer gastar nela por mês.',
                            acao: podeCriar
                                ? OutlinedButton.icon(
                                    onPressed: () => _abrirFormulario(),
                                    icon: const Icon(Icons.add_rounded),
                                    label: const Text('Definir o primeiro'),
                                  )
                                : null,
                          ),
                        )
                      : Painel(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Column(
                            children: [
                              for (var i = 0; i < dados.orcamentos.length; i++) ...[
                                if (i > 0) Divider(indent: 66, endIndent: 16, color: cores.borda.withValues(alpha: 0.6)),
                                _linha(dados.orcamentos[i]),
                              ],
                            ],
                          ),
                        ),
                ),
                if (dados.categoriasSemOrcamento.isNotEmpty) ...[
                  const SizedBox(height: Espaco.secao),
                  const Entrada(indice: 2, child: TituloSecao('Sem limite definido')),
                  Entrada(
                    indice: 2,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final nome in dados.categoriasSemOrcamento)
                          _ChipNovo(
                            nome: nome,
                            categoria: _categorias[nome],
                            onTap: () => _abrirFormulario(categoria: nome),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _linha(Orcamento o) {
    return Dismissible(
      key: ValueKey('orcamento-${o.id}'),
      direction: DismissDirection.endToStart,
      background: const _FundoExcluir(),
      confirmDismiss: (_) => _excluir(o),
      onDismissed: (_) {
        final dados = _dados;
        if (dados != null) {
          setState(() {
            _dados = OrcamentosDoMes(
              orcamentos: dados.orcamentos.where((x) => x.id != o.id).toList(),
              total: dados.total,
              categoriasSemOrcamento: dados.categoriasSemOrcamento,
            );
          });
        }
        _carregar();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: LinhaOrcamento(
          orcamento: o,
          categoria: _categorias[o.categoria],
          onTap: () => _abrirFormulario(orcamento: o),
        ),
      ),
    );
  }
}

// --------------------------------------------------------------- medidor

({String texto, IconData icone}) _rotuloStatus(StatusOrcamento? status) => switch (status) {
      StatusOrcamento.good => (texto: 'Dentro do orçamento', icone: Icons.check_circle_rounded),
      StatusOrcamento.warning => (texto: 'Perto do limite', icone: Icons.warning_rounded),
      StatusOrcamento.critical => (texto: 'Orçamento estourado', icone: Icons.report_rounded),
      null => (texto: 'Nenhum limite definido', icone: Icons.info_rounded),
    };

Color _corStatus(CoresApp cores, StatusOrcamento? status) => switch (status) {
      StatusOrcamento.good => cores.receita,
      StatusOrcamento.warning => cores.alerta,
      StatusOrcamento.critical => cores.perigo,
      null => cores.textoMudo,
    };

/// Velocimetro do total do mes (BudgetGaugeCard): 40 tracos num arco de 270
/// graus que acendem um a um ate o percentual gasto.
class _Medidor extends StatelessWidget {
  const _Medidor({super.key, required this.total, required this.mes});

  final TotalOrcamentos total;
  final DateTime mes;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final status = total.limite > 0 ? total.status : null;
    final cor = _corStatus(cores, status);
    final rotulo = _rotuloStatus(status);
    final percentual = total.limite > 0 ? total.percentual : 0.0;
    final restante = total.limite - total.gasto;
    final esconder = PreferenciasScope.de(context).esconderValores;

    // Quanto ainda da pra gastar por dia (so no mes corrente).
    final agora = DateTime.now();
    final mesAtual = mes.year == agora.year && mes.month == agora.month;
    final diasNoMes = DateTime(mes.year, mes.month + 1, 0).day;
    final diasRestantes = diasNoMes - agora.day + 1;
    final porDia = mesAtual && restante > 0 && total.limite > 0 ? restante / diasRestantes : null;

    return Painel(
      child: Column(
        children: [
          const Align(alignment: Alignment.centerLeft, child: Sobrescrito('Orçamento do mês')),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, r) {
              final lado = math.min(r.maxWidth, 230.0);
              return Semantics(
                label: '${(percentual * 100).round()}% do orçamento do mês utilizado',
                child: SizedBox(
                  width: lado,
                  height: lado * 0.88,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: percentual),
                    duration: const Duration(milliseconds: 1500),
                    curve: curvaSuave,
                    builder: (context, t, _) => CustomPaint(
                      size: Size(lado, lado),
                      painter: _PintorVelocimetro(
                        progresso: t.clamp(0, 1).toDouble(),
                        cor: cor,
                        trilho: cores.texto.withValues(alpha: cores.escuro ? 0.1 : 0.09),
                        excedeu: t > 1,
                      ),
                      child: Padding(
                        padding: EdgeInsets.only(top: lado * 0.12),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${(t * 100).round()}%',
                                style: TextStyle(
                                  fontSize: lado * 0.19,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -1.6,
                                  height: 1,
                                  color: t > 1 ? cor : cores.texto,
                                  fontFeatures: const [FontFeature.tabularFigures()],
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text('utilizado', style: TextStyle(fontSize: 12.5, color: cores.textoMudo)),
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
          Text.rich(
            TextSpan(
              style: TextStyle(fontSize: 14, color: cores.textoMudo),
              children: [
                TextSpan(
                  text: valorVisivel(context, total.gasto),
                  style: TextStyle(fontWeight: FontWeight.w700, color: cores.texto),
                ),
                const TextSpan(text: ' de '),
                TextSpan(text: valorVisivel(context, total.limite)),
              ],
            ),
            style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()]),
          ),
          const SizedBox(height: 10),
          Selo(texto: rotulo.texto, cor: cor, icone: rotulo.icone),
          if (total.limite > 0) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: cores.mudo.withValues(alpha: cores.escuro ? 0.5 : 0.6),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _MiniDado(
                      rotulo: restante >= 0 ? 'Ainda pode gastar' : 'Passou do limite',
                      valor: valorVisivel(context, restante.abs()),
                      cor: restante >= 0 ? cores.texto : cores.perigo,
                    ),
                  ),
                  if (porDia != null) ...[
                    Container(width: 1, height: 30, color: cores.borda),
                    const SizedBox(width: 14),
                    Expanded(
                      child: _MiniDado(
                        rotulo: diasRestantes == 1 ? 'Hoje, último dia' : 'Por dia (${diasRestantes}d)',
                        valor: esconder ? r'R$ •••' : moeda(porDia),
                        cor: cores.texto,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MiniDado extends StatelessWidget {
  const _MiniDado({required this.rotulo, required this.valor, required this.cor});

  final String rotulo;
  final String valor;
  final Color cor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(rotulo, style: TextStyle(fontSize: 11.5, color: context.cores.textoMudo)),
        const SizedBox(height: 2),
        Text(
          valor,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: cor,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _PintorVelocimetro extends CustomPainter {
  _PintorVelocimetro({required this.progresso, required this.cor, required this.trilho, required this.excedeu});

  /// 0..1 (ja limitado).
  final double progresso;
  final Color cor;
  final Color trilho;
  final bool excedeu;

  static const _segmentos = 40;
  static const _arco = 270 * math.pi / 180;
  static const _inicio = math.pi / 2 + (2 * math.pi - _arco) / 2;

  @override
  void paint(Canvas canvas, Size size) {
    final lado = size.width;
    final centro = Offset(lado / 2, lado / 2);
    final raio = lado / 2;

    // Arco fino interno: trilho + progresso em degrade.
    final raioInterno = raio * 0.66;
    final retangulo = Rect.fromCircle(center: centro, radius: raioInterno);
    canvas.drawArc(
      retangulo,
      _inicio,
      _arco,
      false,
      Paint()
        ..color = trilho
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3,
    );
    if (progresso > 0) {
      canvas.drawArc(
        retangulo,
        _inicio,
        _arco * progresso,
        false,
        Paint()
          ..shader = ui.Gradient.sweep(
            centro,
            [cor.withValues(alpha: 0.25), cor],
            const [0, 1],
            TileMode.clamp,
            _inicio,
            _inicio + _arco * progresso + 0.001,
          )
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 3,
      );
    }

    // Tracos externos que acendem.
    final acesos = (progresso * _segmentos).round();
    final dentro = raio * 0.79;
    final fora = raio * 0.97;
    for (var i = 0; i < _segmentos; i++) {
      final angulo = _inicio + i * _arco / (_segmentos - 1);
      final direcao = Offset(math.cos(angulo), math.sin(angulo));
      final aceso = i < acesos;
      final ultimo = aceso && i == acesos - 1;
      final p1 = centro + direcao * dentro;
      final p2 = centro + direcao * (ultimo ? fora + 3 : fora);
      final pincel = Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = ultimo ? 5 : 4
        ..color = aceso ? cor.withValues(alpha: 0.45 + 0.55 * (i + 1) / acesos) : trilho;
      if (ultimo) {
        canvas.drawLine(
          p1,
          p2,
          Paint()
            ..strokeCap = StrokeCap.round
            ..strokeWidth = 10
            ..color = cor.withValues(alpha: excedeu ? 0.7 : 0.5)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
        );
      }
      canvas.drawLine(p1, p2, pincel);
    }
  }

  @override
  bool shouldRepaint(_PintorVelocimetro antigo) =>
      antigo.progresso != progresso || antigo.cor != cor || antigo.trilho != trilho || antigo.excedeu != excedeu;
}

// ------------------------------------------------------------------ pecas

class _ChipNovo extends StatelessWidget {
  const _ChipNovo({required this.nome, required this.categoria, required this.onTap});

  final String nome;
  final Categoria? categoria;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final cor = corDaChave(categoria?.cor, Theme.of(context).brightness);
    return Pressionavel(
      onTap: onTap,
      escala: 0.92,
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
        decoration: BoxDecoration(
          color: cores.card.withValues(alpha: cores.escuro ? 0.6 : 0.9),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: cores.borda),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconeCategoria(icone: iconeDaChave(categoria?.icone), cor: cor, tamanho: 28),
            const SizedBox(width: 8),
            Text(nome, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500)),
            const SizedBox(width: 6),
            Icon(Icons.add_rounded, size: 17, color: cores.primaria),
          ],
        ),
      ),
    );
  }
}

class _FundoExcluir extends StatelessWidget {
  const _FundoExcluir();

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Container(
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 22),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [cores.perigo.withValues(alpha: 0), cores.perigo.withValues(alpha: 0.22)]),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Excluir', style: TextStyle(color: cores.perigo, fontWeight: FontWeight.w600)),
          const SizedBox(width: 6),
          Icon(Icons.delete_rounded, color: cores.perigo),
        ],
      ),
    );
  }
}

// -------------------------------------------------------------- formulario

class _FormOrcamento extends StatefulWidget {
  const _FormOrcamento({
    required this.disponiveis,
    required this.categorias,
    required this.mes,
    this.orcamento,
    this.inicial,
    this.onExcluir,
  });

  final Orcamento? orcamento;

  /// Categorias de despesa ainda sem limite (so na criacao).
  final List<String> disponiveis;
  final String? inicial;
  final Map<String, Categoria> categorias;
  final DateTime mes;
  final Future<bool> Function()? onExcluir;

  @override
  State<_FormOrcamento> createState() => _FormOrcamentoState();
}

class _FormOrcamentoState extends State<_FormOrcamento> {
  late final TextEditingController _limite =
      TextEditingController(text: widget.orcamento == null ? '' : valorParaCampo(widget.orcamento!.limite));
  late String? _categoria = widget.orcamento?.categoria ??
      (widget.disponiveis.contains(widget.inicial)
          ? widget.inicial
          : (widget.disponiveis.isEmpty ? null : widget.disponiveis.first));

  bool _tentou = false;
  bool _salvando = false;
  String? _erro;

  bool get _editando => widget.orcamento != null;

  @override
  void dispose() {
    _limite.dispose();
    super.dispose();
  }

  String? get _erroLimite {
    if (!_tentou) return null;
    final v = lerValor(_limite.text);
    if (v == null) return 'Informe um limite maior que zero.';
    if (v > _valorMaximo) return 'Limite máximo: ${moeda(_valorMaximo)}.';
    return null;
  }

  void _somar(double quanto) {
    HapticFeedback.selectionClick();
    final atual = lerValor(_limite.text) ?? 0;
    final novo = math.min(atual + quanto, _valorMaximo);
    final texto = valorParaCampo(novo);
    setState(() {
      _limite.value = TextEditingValue(text: texto, selection: TextSelection.collapsed(offset: texto.length));
    });
  }

  Future<void> _salvar() async {
    setState(() {
      _tentou = true;
      _erro = null;
    });
    final limite = lerValor(_limite.text);
    final categoria = _categoria;
    if (_erroLimite != null) {
      HapticFeedback.heavyImpact();
      return;
    }
    if (categoria == null) {
      HapticFeedback.heavyImpact();
      setState(() => _erro = 'Escolha uma categoria.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _salvando = true);
    final api = AppScope.api(context);
    try {
      await api.salvarOrcamento(categoria, limite!);
      if (!mounted) return;
      Navigator.of(context).pop(_editando ? 'Orçamento atualizado.' : 'Orçamento definido.');
    } catch (e) {
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      setState(() {
        _salvando = false;
        _erro = mensagemDeErro(e);
      });
    }
  }

  Future<void> _excluir() async {
    final excluiu = await widget.onExcluir!();
    if (excluiu && mounted) Navigator.of(context).pop('');
  }

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final brilho = Theme.of(context).brightness;
    final o = widget.orcamento;
    final categoria = _categoria == null ? null : widget.categorias[_categoria];
    final cor = corDaChave(categoria?.cor, brilho);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (o != null) ...[
          // Categoria fixa + como esta o mes.
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: cor.withValues(alpha: 0.25)),
            ),
            child: Row(
              children: [
                IconeCategoria(icone: iconeDaChave(categoria?.icone), cor: cor, tamanho: 46),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(o.categoria, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: -0.3)),
                      const SizedBox(height: 2),
                      Text(
                        'Gasto em ${mesPorExtensoCurto(widget.mes)}: ${valorVisivel(context, o.gasto)} '
                        '(${(o.percentual * 100).round()}%)',
                        style: TextStyle(fontSize: 12.5, color: cores.textoMudo),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ] else ...[
          Text(
            'Defina um limite mensal para uma categoria de despesa.',
            style: TextStyle(fontSize: 13, color: cores.textoMudo),
          ),
          const SizedBox(height: 16),
          const Sobrescrito('Categoria'),
          const SizedBox(height: 10),
          if (widget.disponiveis.isEmpty)
            Text('Todas as categorias de despesa já têm limite.', style: TextStyle(color: cores.textoMudo))
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final nome in widget.disponiveis)
                  _ChipEscolha(
                    nome: nome,
                    icone: iconeDaChave(widget.categorias[nome]?.icone),
                    cor: corDaChave(widget.categorias[nome]?.cor, brilho),
                    ativa: nome == _categoria,
                    onTap: _salvando
                        ? null
                        : () => setState(() {
                              _categoria = nome;
                              _erro = null;
                            }),
                  ),
              ],
            ),
        ],
        const SizedBox(height: 20),
        TextField(
          controller: _limite,
          enabled: !_salvando,
          autofocus: o != null || widget.inicial != null,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          autocorrect: false,
          enableSuggestions: false,
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
          textInputAction: TextInputAction.done,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _salvar(),
          style: const TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w700,
            letterSpacing: -1,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
          decoration: InputDecoration(
            labelText: 'Limite mensal',
            hintText: '0,00',
            prefixText: r'R$ ',
            prefixStyle: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: cores.textoMudo),
            errorText: _erroLimite,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            for (final v in const [50.0, 100.0, 500.0]) ...[
              if (v != 50) const SizedBox(width: 8),
              Expanded(
                child: Pressionavel(
                  onTap: _salvando ? null : () => _somar(v),
                  escala: 0.92,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: cores.primaria.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: cores.primaria.withValues(alpha: 0.25)),
                    ),
                    child: Text(
                      '+ ${moeda(v).replaceAll(',00', '')}',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: cores.primaria),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          child: _erro == null
              ? const SizedBox(height: 22)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(4, 14, 4, 12),
                  child: Row(
                    children: [
                      Icon(Icons.error_rounded, size: 16, color: cores.perigo),
                      const SizedBox(width: 8),
                      Expanded(child: Text(_erro!, style: TextStyle(color: cores.perigo, fontSize: 13))),
                    ],
                  ),
                ),
        ),
        BotaoPrincipal(
          rotulo: _editando ? 'Salvar alterações' : 'Definir orçamento',
          icone: _editando ? Icons.check_rounded : Icons.savings_rounded,
          carregando: _salvando,
          onTap: _categoria == null ? null : _salvar,
        ),
        if (widget.onExcluir != null) ...[
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: _salvando ? null : _excluir,
            style: TextButton.styleFrom(foregroundColor: cores.perigo, minimumSize: const Size.fromHeight(48)),
            icon: const Icon(Icons.delete_outline_rounded),
            label: const Text('Excluir orçamento'),
          ),
        ],
      ],
    );
  }
}

class _ChipEscolha extends StatelessWidget {
  const _ChipEscolha({required this.nome, required this.icone, required this.cor, required this.ativa, required this.onTap});

  final String nome;
  final IconData icone;
  final Color cor;
  final bool ativa;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Semantics(
      button: true,
      selected: ativa,
      child: Pressionavel(
        onTap: onTap,
        escala: 0.92,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: curvaSuave,
          padding: const EdgeInsets.fromLTRB(8, 7, 12, 7),
          decoration: BoxDecoration(
            color: ativa ? cor.withValues(alpha: 0.16) : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: ativa ? cor.withValues(alpha: 0.75) : cores.borda, width: ativa ? 1.5 : 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(color: cor.withValues(alpha: ativa ? 0.25 : 0.14), shape: BoxShape.circle),
                child: Icon(icone, size: 14, color: cor),
              ),
              const SizedBox(width: 7),
              Text(
                nome,
                style: TextStyle(fontSize: 13.5, fontWeight: ativa ? FontWeight.w600 : FontWeight.w500, color: cores.texto),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
