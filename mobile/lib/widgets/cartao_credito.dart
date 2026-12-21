import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../api/models.dart';
import '../ui/categoria_visual.dart';
import '../ui/formatos.dart';
import 'visual.dart';

/// Pilula de status da fatura, legivel em cima do degrade do cartao.
class SeloFatura extends StatelessWidget {
  const SeloFatura({super.key, required this.status, this.sobreCartao = true});

  final StatusFatura status;

  /// true = em cima do cartao (fundo branco translucido).
  final bool sobreCartao;

  @override
  Widget build(BuildContext context) {
    final (icone, cor) = switch (status) {
      StatusFatura.aberta => (Icons.lock_open_rounded, const Color(0xFF7BA4F0)),
      StatusFatura.fechada => (Icons.lock_rounded, const Color(0xFFEDA100)),
      StatusFatura.vencida => (Icons.warning_rounded, const Color(0xFFFF6467)),
      StatusFatura.paga => (Icons.check_circle_rounded, const Color(0xFF3DD39A)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: sobreCartao ? Colors.black.withValues(alpha: 0.22) : cor.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: sobreCartao ? Colors.white.withValues(alpha: 0.2) : cor.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icone, size: 12, color: sobreCartao ? Colors.white : cor),
          const SizedBox(width: 4),
          Text(
            status.rotulo,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: sobreCartao ? Colors.white : cor),
          ),
        ],
      ),
    );
  }
}

/// "fecha 3 jan" (aberta) ou "vence em 5 dias" / "venceu há 2 dias" / "paga".
String prazoDaFatura(FaturaResumo f, [DateTime? agora]) {
  final hoje = agora ?? DateTime.now();
  final h = DateTime(hoje.year, hoje.month, hoje.day);
  if (f.status == StatusFatura.paga) return 'paga · venceu ${dataCurtaSemAno(f.vencimento)}';
  if (f.status == StatusFatura.aberta) return 'fecha ${dataCurtaSemAno(f.fechamento)} · vence ${dataCurtaSemAno(f.vencimento)}';
  final dias = f.vencimento.difference(h).inDays;
  if (dias == 0) return 'vence hoje';
  if (dias > 0) return 'vence em $dias ${dias == 1 ? 'dia' : 'dias'}';
  return 'venceu há ${-dias} ${dias == -1 ? 'dia' : 'dias'}';
}

/// Proporcao de cartao real (85,6 x 54 mm).
const proporcaoCartao = 1.586;

/// Cartao de credito desenhado (CartaoVisual do site): degrade na cor do
/// cartao, chip, simbolo de aproximacao, brilho diagonal e linhas finas.
class CartaoCredito extends StatelessWidget {
  const CartaoCredito({
    super.key,
    required this.nome,
    required this.cor,
    this.rotuloDestaque,
    this.destaque,
    this.rodape,
    this.selo,
    this.arquivado = false,
  });

  final String nome;

  /// Chave da paleta de categorias ("violeta", "azul"...).
  final String cor;
  final String? rotuloDestaque;

  /// Valor em destaque no meio (ex.: fatura atual).
  final Widget? destaque;
  final String? rodape;

  /// Pilula no canto (ex.: "Paga", "Fechada").
  final Widget? selo;
  final bool arquivado;

  @override
  Widget build(BuildContext context) {
    final base = corDaChave(cor, Brightness.light);
    return AspectRatio(
      aspectRatio: proporcaoCartao,
      child: _FundoCartao(
        cor: base,
        arquivado: arquivado,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      nome,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                        shadows: [Shadow(color: Color(0x40000000), blurRadius: 6)],
                      ),
                    ),
                  ),
                  if (selo != null) ...[selo!, const SizedBox(width: 8)],
                  Transform.rotate(
                    angle: math.pi / 2,
                    child: Icon(Icons.wifi_rounded, color: Colors.white.withValues(alpha: 0.85), size: 20),
                  ),
                ],
              ),
              const Spacer(),
              const _Chip(),
              const SizedBox(height: 10),
              if (rotuloDestaque != null)
                Text(
                  rotuloDestaque!.toUpperCase(),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.75),
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.5,
                  ),
                ),
              if (destaque != null)
                DefaultTextStyle.merge(
                  style: const TextStyle(color: Colors.white),
                  child: destaque!,
                ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      rodape ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.82), fontSize: 12),
                    ),
                  ),
                  const _Circulos(),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Verso do cartao: mesmo fundo, conteudo livre (detalhes da fatura).
class VersoCartao extends StatelessWidget {
  const VersoCartao({super.key, required this.cor, required this.child});

  final String cor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: proporcaoCartao,
      child: _FundoCartao(
        cor: corDaChave(cor, Brightness.light),
        verso: true,
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: Colors.white),
          child: IconTheme.merge(
            data: const IconThemeData(color: Colors.white),
            child: Padding(padding: const EdgeInsets.fromLTRB(20, 16, 20, 16), child: child),
          ),
        ),
      ),
    );
  }
}

class _FundoCartao extends StatelessWidget {
  const _FundoCartao({required this.cor, required this.child, this.arquivado = false, this.verso = false});

  final Color cor;
  final Widget child;
  final bool arquivado;
  final bool verso;

  @override
  Widget build(BuildContext context) {
    final escura = Color.lerp(cor, Colors.black, 0.5)!;
    final clara = Color.lerp(cor, Colors.white, 0.35)!;
    Widget cartao = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(color: escura.withValues(alpha: 0.55), blurRadius: 30, spreadRadius: -10, offset: const Offset(0, 16)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: verso ? [escura, cor] : [cor, escura],
                ),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: verso ? Alignment.bottomLeft : Alignment.topRight,
                  radius: 1.25,
                  colors: [clara.withValues(alpha: 0.85), clara.withValues(alpha: 0)],
                  stops: const [0, 0.55],
                ),
              ),
            ),
            const CustomPaint(painter: _PintorLinhas()),
            // Brilho diagonal.
            Positioned(
              left: -60,
              right: -60,
              top: -140,
              height: 220,
              child: Transform.rotate(
                angle: 0.2,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.white.withValues(alpha: 0.28), Colors.white.withValues(alpha: 0)],
                    ),
                  ),
                ),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
              ),
            ),
            child,
          ],
        ),
      ),
    );
    if (arquivado) {
      cartao = Opacity(
        opacity: 0.6,
        child: ColorFiltered(colorFilter: const ColorFilter.matrix(_cinza), child: cartao),
      );
    }
    return cartao;
  }
}

const List<double> _cinza = [
  0.2126, 0.7152, 0.0722, 0, 0, //
  0.2126, 0.7152, 0.0722, 0, 0,
  0.2126, 0.7152, 0.0722, 0, 0,
  0, 0, 0, 1, 0,
];

/// Textura de linhas finas inclinadas (aspecto de cartao fisico).
class _PintorLinhas extends CustomPainter {
  const _PintorLinhas();

  @override
  void paint(Canvas canvas, Size size) {
    final pincel = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..strokeWidth = 1;
    const passo = 7.0;
    final inclinacao = size.height * math.tan(25 * math.pi / 180);
    for (var x = -inclinacao; x < size.width; x += passo) {
      canvas.drawLine(Offset(x, size.height), Offset(x + inclinacao, 0), pincel);
    }
  }

  @override
  bool shouldRepaint(_PintorLinhas antigo) => false;
}

class _Chip extends StatelessWidget {
  const _Chip();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 29,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF3DC9B), Color(0xFFD4B25C), Color(0xFFA8873C)],
        ),
        border: Border.all(color: Colors.black.withValues(alpha: 0.15)),
      ),
      child: CustomPaint(painter: _PintorChip()),
    );
  }
}

class _PintorChip extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.black.withValues(alpha: 0.16)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(size.width * 0.33, 0), Offset(size.width * 0.33, size.height), p);
    canvas.drawLine(Offset(size.width * 0.67, 0), Offset(size.width * 0.67, size.height), p);
    canvas.drawLine(Offset(0, size.height / 2), Offset(size.width, size.height / 2), p);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: size.center(Offset.zero), width: size.width * 0.3, height: size.height * 0.45),
        const Radius.circular(3),
      ),
      p,
    );
  }

  @override
  bool shouldRepaint(_PintorChip antigo) => false;
}

class _Circulos extends StatelessWidget {
  const _Circulos();

  @override
  Widget build(BuildContext context) {
    Widget bola(double alfa) => Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: alfa)),
        );
    return SizedBox(
      width: 38,
      height: 24,
      child: Stack(children: [bola(0.35), Positioned(left: 14, child: bola(0.2))]),
    );
  }
}

// ------------------------------------------------------------- flip

/// Gira o cartao em Y mostrando [verso] -- controlado por [virado].
class CartaoVirando extends StatelessWidget {
  const CartaoVirando({super.key, required this.frente, required this.verso, required this.virado});

  final Widget frente;
  final Widget verso;
  final bool virado;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: virado ? 1 : 0),
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeInOutBack,
      builder: (context, t, _) {
        final angulo = t * math.pi;
        final mostrandoVerso = angulo > math.pi / 2;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0012)
            ..rotateY(angulo),
          child: mostrandoVerso
              ? Transform(alignment: Alignment.center, transform: Matrix4.rotationY(math.pi), child: verso)
              : frente,
        );
      },
    );
  }
}

// ------------------------------------------------------------- carteira

class ItemCarteira {
  const ItemCarteira({required this.id, required this.frente, required this.verso});

  final String id;
  final Widget frente;
  final Widget verso;
}

/// Cartoes empilhados como numa carteira: so o topo dos de tras aparece.
/// Tocar num de tras traz pra frente; tocar no da frente vira o cartao.
class Carteira extends StatefulWidget {
  const Carteira({super.key, required this.itens, this.onAbrir, this.espacamento = 42});

  final List<ItemCarteira> itens;

  /// Toque longo no cartao da frente (ex.: abrir o detalhe).
  final ValueChanged<String>? onAbrir;
  final double espacamento;

  @override
  State<Carteira> createState() => _CarteiraState();
}

class _CarteiraState extends State<Carteira> {
  late List<String> _ordem = widget.itens.map((i) => i.id).toList();
  String? _virado;

  @override
  void didUpdateWidget(Carteira antigo) {
    super.didUpdateWidget(antigo);
    final ids = widget.itens.map((i) => i.id).toList();
    // Mantem a ordem escolhida; cartoes novos entram atras, removidos saem.
    _ordem = [
      ..._ordem.where(ids.contains),
      ...ids.where((id) => !_ordem.contains(id)),
    ];
  }

  void _tocar(String id) {
    final frente = _ordem.last;
    if (id == frente) {
      HapticFeedback.lightImpact();
      setState(() => _virado = _virado == id ? null : id);
    } else {
      HapticFeedback.selectionClick();
      setState(() {
        _virado = null;
        _ordem
          ..remove(id)
          ..add(id);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final porId = {for (final i in widget.itens) i.id: i};
    final n = _ordem.length;
    if (n == 0) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, restricoes) {
        final altura = restricoes.maxWidth / proporcaoCartao;
        return SizedBox(
          height: altura + (n - 1) * widget.espacamento,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (var pos = 0; pos < n; pos++)
                AnimatedPositioned(
                  key: ValueKey(_ordem[pos]),
                  duration: const Duration(milliseconds: 520),
                  curve: curvaSuave,
                  top: pos * widget.espacamento,
                  left: 0,
                  right: 0,
                  child: AnimatedScale(
                    // Os de tras um pouco menores: profundidade.
                    scale: 1 - (n - 1 - pos) * 0.035,
                    alignment: Alignment.topCenter,
                    duration: const Duration(milliseconds: 520),
                    curve: curvaSuave,
                    child: Pressionavel(
                      escala: 0.98,
                      onTap: () => _tocar(_ordem[pos]),
                      onLongPress: widget.onAbrir == null ? null : () => widget.onAbrir!(_ordem[pos]),
                      child: CartaoVirando(
                        frente: porId[_ordem[pos]]!.frente,
                        verso: porId[_ordem[pos]]!.verso,
                        virado: _virado == _ordem[pos],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
