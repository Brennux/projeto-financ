import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/formatos.dart';
import '../ui/preferencias.dart';
import '../ui/tema.dart';

/// Curva "sai rapido e assenta devagar" usada no site (cubic-bezier(0.22,1,0.36,1)).
const curvaSuave = Cubic(0.22, 1, 0.36, 1);

// ------------------------------------------------------------------ fundo

/// Fundo vivo (FundoAmbiente do site, mais forte no topo como uma aurora):
/// luzes difusas na cor da paleta que derivam devagar.
class FundoAmbiente extends StatefulWidget {
  const FundoAmbiente({super.key, required this.child, this.intensidade = 1});

  final Widget child;

  /// 1 = tela inicial (aurora cheia); menor nas telas internas.
  final double intensidade;

  @override
  State<FundoAmbiente> createState() => _FundoAmbienteState();
}

class _FundoAmbienteState extends State<FundoAmbiente> with SingleTickerProviderStateMixin {
  // No PWA (navegador) a aurora fica parada: redesenhar a tela inteira a 60 quadros
  // por segundo, com o vidro da barra desfocando por cima, deixa o Safari do iPhone lento.
  late final AnimationController _deriva = AnimationController(vsync: this, duration: const Duration(seconds: 18), value: 0.5);

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) _deriva.repeat(reverse: true);
  }

  @override
  void dispose() {
    _deriva.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final reduzir = MediaQuery.of(context).disableAnimations;
    return ColoredBox(
      color: cores.fundo,
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: AnimatedBuilder(
              animation: _deriva,
              builder: (context, _) => CustomPaint(
                painter: _PintorAurora(
                  t: reduzir ? 0.5 : curvaSuave.transform(_deriva.value),
                  a: cores.primaria,
                  b: cores.primaria2,
                  escuro: cores.escuro,
                  intensidade: widget.intensidade,
                ),
              ),
            ),
          ),
          widget.child,
        ],
      ),
    );
  }
}

class _PintorAurora extends CustomPainter {
  _PintorAurora({required this.t, required this.a, required this.b, required this.escuro, required this.intensidade});

  final double t;
  final Color a;
  final Color b;
  final bool escuro;
  final double intensidade;

  void _luz(Canvas canvas, Offset centro, double raio, Color cor, double alfa) {
    final pincel = Paint()
      ..shader = ui.Gradient.radial(
        centro,
        raio,
        [cor.withValues(alpha: alfa * intensidade), cor.withValues(alpha: 0)],
      );
    canvas.drawCircle(centro, raio, pincel);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final forte = escuro ? 1.0 : 0.6;
    _luz(canvas, Offset(w * (0.1 + 0.25 * t), -w * 0.15 + 40 * t), w * 1.05, a, 0.42 * forte);
    _luz(canvas, Offset(w * (0.95 - 0.2 * t), w * 0.05 + 60 * t), w * 0.85, b, 0.34 * forte);
    _luz(canvas, Offset(w * (0.5 + 0.1 * math.sin(t * math.pi)), w * 0.55), w * 0.7, a, 0.12 * forte);
  }

  @override
  bool shouldRepaint(_PintorAurora antigo) =>
      antigo.t != t || antigo.a != a || antigo.b != b || antigo.intensidade != intensidade;
}

// ------------------------------------------------------------- superficies

/// Card do app: fundo do card da paleta, translucido no escuro, borda fina,
/// brilho de 1px no topo (luz vindo de cima) e sombra no tom da paleta.
class Painel extends StatelessWidget {
  const Painel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.raio = 24,
    this.onTap,
    this.cor,
    this.gradiente,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double raio;
  final VoidCallback? onTap;
  final Color? cor;
  final Gradient? gradiente;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final forma = BorderRadius.circular(raio);
    Widget conteudo = DecoratedBox(
      decoration: BoxDecoration(
        color: gradiente == null ? (cor ?? cores.card.withValues(alpha: cores.escuro ? 0.72 : 0.92)) : null,
        gradient: gradiente,
        borderRadius: forma,
        border: Border.all(color: cores.borda),
        boxShadow: cores.sombraCard,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: forma,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.center,
            colors: [Colors.white.withValues(alpha: cores.escuro ? 0.04 : 0.35), Colors.white.withValues(alpha: 0)],
          ),
        ),
        child: Padding(padding: padding, child: child),
      ),
    );
    if (onTap != null) conteudo = Pressionavel(onTap: onTap, child: conteudo);
    return conteudo;
  }
}

/// Vidro fosco (barra de navegacao, avisos): desfoca o que passa por baixo.
class Vidro extends StatelessWidget {
  const Vidro({super.key, required this.child, this.raio = 999, this.padding = EdgeInsets.zero, this.opacidade});

  final Widget child;
  final double raio;
  final EdgeInsetsGeometry padding;
  final double? opacidade;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final forma = BorderRadius.circular(raio);
    Widget vidro(double alfa) => DecoratedBox(
          decoration: BoxDecoration(
            color: cores.popover.withValues(alpha: alfa),
            borderRadius: forma,
            border: Border.all(color: cores.escuro ? Colors.white.withValues(alpha: 0.09) : cores.borda),
          ),
          child: Padding(padding: padding, child: child),
        );
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: forma, boxShadow: cores.sombraCard),
      child: ClipRRect(
        borderRadius: forma,
        // No navegador o desfoque refaz tudo o que passa por baixo a cada quadro (caro no
        // Safari do iPhone): la o vidro vira um fundo quase solido, sem blur.
        child: kIsWeb
            ? vidro(opacidade ?? (cores.escuro ? 0.9 : 0.94))
            : BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                child: vidro(opacidade ?? (cores.escuro ? 0.62 : 0.78)),
              ),
      ),
    );
  }
}

// --------------------------------------------------------------- interacao

/// Encolhe de leve ao tocar + toque haptico: da "peso" a cards e botoes.
class Pressionavel extends StatefulWidget {
  const Pressionavel({super.key, required this.child, this.onTap, this.onLongPress, this.escala = 0.965});

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double escala;

  @override
  State<Pressionavel> createState() => _PressionavelState();
}

class _PressionavelState extends State<Pressionavel> {
  bool _pressionado = false;

  void _marcar(bool valor) {
    if (_pressionado != valor) setState(() => _pressionado = valor);
  }

  @override
  Widget build(BuildContext context) {
    final ativo = widget.onTap != null || widget.onLongPress != null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: ativo ? (_) => _marcar(true) : null,
      onTapUp: ativo ? (_) => _marcar(false) : null,
      onTapCancel: ativo ? () => _marcar(false) : null,
      onTap: widget.onTap == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              widget.onTap!();
            },
      onLongPress: widget.onLongPress == null
          ? null
          : () {
              HapticFeedback.mediumImpact();
              _marcar(false);
              widget.onLongPress!();
            },
      child: AnimatedScale(
        scale: _pressionado ? widget.escala : 1,
        duration: Duration(milliseconds: _pressionado ? 90 : 260),
        curve: _pressionado ? Curves.easeOut : Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}

/// Entrada em cascata (stagger-in do site): sobe e aparece com atraso pelo indice.
class Entrada extends StatelessWidget {
  const Entrada({super.key, required this.child, this.indice = 0, this.deslocamento = 14});

  final Widget child;
  final int indice;
  final double deslocamento;

  @override
  Widget build(BuildContext context) {
    final atraso = math.min(indice, 8) * 55;
    final total = 520 + atraso;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(atraso / total, 1, curve: curvaSuave),
      builder: (context, t, filho) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, (1 - t) * deslocamento), child: filho),
      ),
      child: child,
    );
  }
}

// ------------------------------------------------------------------ valores

/// Valor em reais com os centavos menores ("R$ 24.806,17"), contando ate o
/// numero novo quando muda (odometro do site) e respeitando o olho de
/// esconder valores.
class ValorMonetario extends StatelessWidget {
  const ValorMonetario({
    super.key,
    required this.valor,
    this.estilo,
    this.cor,
    this.sinal = false,
    this.animar = true,
  });

  final double valor;
  final TextStyle? estilo;
  final Color? cor;

  /// Mostra "+" na frente de positivos.
  final bool sinal;
  final bool animar;

  @override
  Widget build(BuildContext context) {
    final esconder = PreferenciasScope.de(context).esconderValores;
    final base = (estilo ?? Theme.of(context).textTheme.headlineLarge!).copyWith(
      color: cor,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    Widget texto(double v) {
      final partes = moedaPartes(v.abs());
      final prefixo = v < 0 ? '−' : (sinal && v > 0 ? '+' : '');
      final menor = base.copyWith(fontSize: (base.fontSize ?? 32) * 0.55, fontWeight: FontWeight.w500);
      return Text.rich(
        TextSpan(children: [
          TextSpan(text: '$prefixo${partes.simbolo} ', style: menor.copyWith(color: (cor ?? base.color)?.withValues(alpha: 0.7))),
          TextSpan(text: partes.inteiro, style: base),
          TextSpan(text: ',${partes.centavos}', style: menor),
        ]),
        maxLines: 1,
      );
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 280),
      transitionBuilder: (filho, animacao) => FadeTransition(
        opacity: animacao,
        child: ScaleTransition(scale: Tween(begin: 0.96, end: 1.0).animate(animacao), child: filho),
      ),
      child: esconder
          ? Text('R\$ ••••••', key: const ValueKey('oculto'), style: base, maxLines: 1)
          : TweenAnimationBuilder<double>(
              key: const ValueKey('visivel'),
              tween: Tween(end: valor),
              duration: animar ? const Duration(milliseconds: 1100) : Duration.zero,
              curve: curvaSuave,
              builder: (context, v, _) => texto(v),
            ),
    );
  }
}

/// Valor pequeno em linha (listas): "R$ 1.234,56" ou "•••" se escondido.
String valorVisivel(BuildContext context, double valor) =>
    PreferenciasScope.de(context).esconderValores ? 'R\$ •••' : moeda(valor);

// ---------------------------------------------------------------- pecas

/// Iniciais num circulo com o degrade da paleta (avatar do site).
class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.nome, this.tamanho = 44});

  final String nome;
  final double tamanho;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Container(
      width: tamanho,
      height: tamanho,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: cores.degrade,
        boxShadow: cores.brilho(0.8),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Text(
        iniciais(nome),
        style: TextStyle(color: cores.textoPrimaria, fontWeight: FontWeight.w700, fontSize: tamanho * 0.34),
      ),
    );
  }
}

/// Botao redondo com rotulo embaixo (atalhos da tela inicial).
class BotaoRedondo extends StatelessWidget {
  const BotaoRedondo({super.key, required this.icone, required this.rotulo, required this.onTap, this.destaque = false});

  final IconData icone;
  final String rotulo;
  final VoidCallback onTap;
  final bool destaque;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Pressionavel(
      onTap: onTap,
      escala: 0.9,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: destaque ? cores.degrade : null,
              color: destaque ? null : cores.card.withValues(alpha: cores.escuro ? 0.7 : 0.95),
              border: Border.all(color: destaque ? Colors.white.withValues(alpha: 0.2) : cores.borda),
              boxShadow: destaque ? cores.brilho() : cores.sombraCard,
            ),
            child: Icon(icone, color: destaque ? cores.textoPrimaria : cores.texto, size: 24),
          ),
          const SizedBox(height: 8),
          Text(rotulo, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: cores.texto)),
        ],
      ),
    );
  }
}

/// Titulo de secao com acao opcional a direita ("Ver tudo").
class TituloSecao extends StatelessWidget {
  const TituloSecao(this.titulo, {super.key, this.acao, this.onAcao});

  final String titulo;
  final String? acao;
  final VoidCallback? onAcao;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Padding(
      padding: const EdgeInsets.only(bottom: Espaco.titulo),
      child: Row(
        children: [
          Expanded(child: Text(titulo, style: Theme.of(context).textTheme.titleMedium)),
          if (acao != null)
            Pressionavel(
              onTap: onAcao,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(acao!, style: TextStyle(color: cores.primaria, fontWeight: FontWeight.w600, fontSize: 13)),
                    Icon(Icons.chevron_right_rounded, size: 18, color: cores.primaria),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Rotulo pequeno em caixa alta e espacado (como os CardTitle do site).
class Sobrescrito extends StatelessWidget {
  const Sobrescrito(this.texto, {super.key, this.cor});

  final String texto;
  final Color? cor;

  @override
  Widget build(BuildContext context) => Text(
        texto.toUpperCase(),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.5,
          color: cor ?? context.cores.textoMudo,
        ),
      );
}

/// Pilula colorida (status, variacao do saldo).
class Selo extends StatelessWidget {
  const Selo({super.key, required this.texto, required this.cor, this.icone});

  final String texto;
  final Color cor;
  final IconData? icone;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: cor.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icone != null) ...[Icon(icone, size: 13, color: cor), const SizedBox(width: 4)],
          Text(texto, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: cor)),
        ],
      ),
    );
  }
}

/// Bolinha com o icone da categoria na cor dela.
class IconeCategoria extends StatelessWidget {
  const IconeCategoria({super.key, required this.icone, required this.cor, this.tamanho = 44});

  final IconData icone;
  final Color cor;
  final double tamanho;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: tamanho,
      height: tamanho,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(tamanho * 0.36),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [cor.withValues(alpha: 0.26), cor.withValues(alpha: 0.12)],
        ),
        border: Border.all(color: cor.withValues(alpha: 0.25)),
      ),
      child: Icon(icone, color: cor, size: tamanho * 0.48),
    );
  }
}

/// Retangulo pulsando no lugar do conteudo enquanto carrega.
class Esqueleto extends StatefulWidget {
  const Esqueleto({super.key, this.largura, this.altura = 16, this.raio = 10});

  final double? largura;
  final double altura;
  final double raio;

  @override
  State<Esqueleto> createState() => _EsqueletoState();
}

class _EsqueletoState extends State<Esqueleto> with SingleTickerProviderStateMixin {
  late final AnimationController _pulso = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _pulso.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return FadeTransition(
      opacity: Tween(begin: 0.45, end: 1.0).animate(CurvedAnimation(parent: _pulso, curve: Curves.easeInOut)),
      child: Container(
        width: widget.largura,
        height: widget.altura,
        decoration: BoxDecoration(
          color: cores.escuro ? Colors.white.withValues(alpha: 0.07) : cores.mudo,
          borderRadius: BorderRadius.circular(widget.raio),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------- aviso

enum TipoAviso { sucesso, erro, info }

OverlayEntry? _avisoAtual;

/// Aviso em pilula que desce do topo (como a "ilha" do iPhone) e some
/// sozinho. Substitui o SnackBar.
void avisar(BuildContext context, String mensagem, {TipoAviso tipo = TipoAviso.sucesso, IconData? icone}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  _avisoAtual?.remove();
  _avisoAtual = null;
  switch (tipo) {
    case TipoAviso.erro:
      HapticFeedback.heavyImpact();
    case TipoAviso.sucesso:
      HapticFeedback.lightImpact();
    case TipoAviso.info:
      break;
  }
  late final OverlayEntry entrada;
  entrada = OverlayEntry(
    builder: (_) => _Aviso(
      mensagem: mensagem,
      tipo: tipo,
      icone: icone,
      aoSumir: () {
        if (_avisoAtual == entrada) _avisoAtual = null;
        if (entrada.mounted) entrada.remove();
      },
    ),
  );
  _avisoAtual = entrada;
  overlay.insert(entrada);
}

class _Aviso extends StatefulWidget {
  const _Aviso({required this.mensagem, required this.tipo, required this.aoSumir, this.icone});

  final String mensagem;
  final TipoAviso tipo;
  final IconData? icone;
  final VoidCallback aoSumir;

  @override
  State<_Aviso> createState() => _AvisoState();
}

class _AvisoState extends State<_Aviso> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
    reverseDuration: const Duration(milliseconds: 260),
  );

  @override
  void initState() {
    super.initState();
    _c.forward();
    Future.delayed(Duration(milliseconds: widget.tipo == TipoAviso.erro ? 3800 : 2600), _fechar);
  }

  Future<void> _fechar() async {
    if (!mounted) return;
    await _c.reverse();
    widget.aoSumir();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final (cor, icone) = switch (widget.tipo) {
      TipoAviso.sucesso => (cores.receita, Icons.check_circle_rounded),
      TipoAviso.erro => (cores.perigo, Icons.error_rounded),
      TipoAviso.info => (cores.primaria, Icons.info_rounded),
    };
    final topo = MediaQuery.of(context).padding.top + 8;
    final animacao = CurvedAnimation(parent: _c, curve: Curves.easeOutBack, reverseCurve: Curves.easeIn);

    return Positioned(
      top: topo,
      left: 16,
      right: 16,
      child: SafeArea(
        top: false,
        child: Center(
          child: FadeTransition(
            opacity: _c,
            child: AnimatedBuilder(
              animation: animacao,
              builder: (context, filho) => Transform.translate(
                offset: Offset(0, (1 - animacao.value) * -40),
                child: Transform.scale(scale: 0.85 + 0.15 * animacao.value, child: filho),
              ),
              child: GestureDetector(
                onTap: _fechar,
                onVerticalDragEnd: (_) => _fechar(),
                child: Material(
                  type: MaterialType.transparency,
                  child: Vidro(
                    opacidade: 0.92,
                    padding: const EdgeInsets.fromLTRB(10, 10, 18, 10),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(color: cor.withValues(alpha: 0.18), shape: BoxShape.circle),
                          child: Icon(widget.icone ?? icone, size: 16, color: cor),
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            widget.mensagem,
                            style: TextStyle(color: cores.texto, fontWeight: FontWeight.w500, fontSize: 13.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Faixa no topo que esconde o conteúdo rolando por baixo da barra de status
/// (hora, bateria): sólida atrás dos ícones e se dissolvendo logo abaixo.
/// Vai por último num Stack que ocupa a tela inteira.
class FaixaStatus extends StatelessWidget {
  const FaixaStatus({super.key});

  @override
  Widget build(BuildContext context) {
    final topo = MediaQuery.paddingOf(context).top;
    if (topo == 0) return const SizedBox.shrink();
    final fundo = context.cores.fundo;
    final total = topo + 22;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: total,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0, topo / total, 1],
              colors: [fundo.withValues(alpha: 0.94), fundo.withValues(alpha: 0.82), fundo.withValues(alpha: 0)],
            ),
          ),
        ),
      ),
    );
  }
}

/// Degradê atrás da barra de navegação flutuante: o conteúdo que rola some
/// suave em vez de ser cortado pela barra. Vai por último num Stack de tela cheia.
class FaixaInferior extends StatelessWidget {
  const FaixaInferior({super.key, this.altura = 120});

  final double altura;

  @override
  Widget build(BuildContext context) {
    final fundo = context.cores.fundo;
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      height: altura + MediaQuery.paddingOf(context).bottom,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const [0, 0.55, 1],
              colors: [fundo.withValues(alpha: 0), fundo.withValues(alpha: 0.75), fundo.withValues(alpha: 0.95)],
            ),
          ),
        ),
      ),
    );
  }
}

/// Medidas de espaçamento do app inteiro -- use estas em vez de números soltos.
abstract final class Espaco {
  /// Margem lateral das telas.
  static const double margem = 20;

  /// Entre seções de uma tela (título + conteúdo).
  static const double secao = 32;

  /// Do título da seção até o conteúdo.
  static const double titulo = 12;

  /// Entre blocos irmãos dentro de uma seção.
  static const double bloco = 12;

  /// Do cabeçalho da tela até o primeiro conteúdo.
  static const double topo = 20;
}
