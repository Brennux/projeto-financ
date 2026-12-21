import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../auth/auth_controller.dart';
import '../ui/categoria_visual.dart';
import '../ui/formatos.dart';
import '../ui/tema.dart';
import '../widgets/comuns.dart';
import '../widgets/visual.dart';
import 'login_tela.dart';

/// Verde do WhatsApp: so como acento (icone, botao de abrir a conversa).
const _verdeWhats = Color(0xFF25D366);

/// Enquanto ha codigo pendente, consulta o vinculo nesse ritmo (igual ao site).
const _intervaloSondagem = Duration(seconds: 2);

/// Sem codigo pendente, so atualiza a pilula do bot de vez em quando.
const _intervaloStatus = Duration(seconds: 15);

/// Bot do WhatsApp: status, numero do bot, vinculo do numero da pessoa
/// (codigo de 6 digitos) e exemplos do que o bot entende. Espelha
/// settings/whatsapp no site.
class WhatsAppTela extends StatefulWidget {
  const WhatsAppTela({super.key});

  @override
  State<WhatsAppTela> createState() => _WhatsAppTelaState();
}

class _WhatsAppTelaState extends State<WhatsAppTela> with WidgetsBindingObserver {
  InfoWhatsApp? _info;
  List<Categoria> _categorias = const [];
  String? _erro;
  bool _carregando = true;

  CodigoWhatsApp? _codigo;
  DateTime? _codigoGeradoEm;
  bool _expirou = false;
  bool _gerando = false;
  bool _desvinculando = false;
  bool _consultando = false;

  Timer? _sondagem;
  Timer? _atualizaStatus;

  bool get _pendente => _codigo != null && !_expirou && !(_info?.vinculado ?? false);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _carregar();
    _atualizaStatus = Timer.periodic(_intervaloStatus, (_) {
      if (!_pendente) _consultar();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sondagem?.cancel();
    _atualizaStatus?.cancel();
    super.dispose();
  }

  // Voltando do WhatsApp (depois de mandar o codigo), confere na hora.
  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    if (estado == AppLifecycleState.resumed) _consultar();
  }

  Future<void> _carregar() async {
    final api = AppScope.api(context);
    try {
      final info = await api.whatsapp();
      final categorias = await api.categorias().catchError((_) => <Categoria>[]);
      if (!mounted) return;
      setState(() {
        _info = info;
        _categorias = categorias;
        _erro = null;
        _carregando = false;
      });
    } catch (e) {
      if (!mounted || e is NaoAutenticadoException) return;
      setState(() {
        _erro = mensagemDeErro(e);
        _carregando = false;
      });
    }
  }

  /// Consulta silenciosa (sondagem / status): erro de rede nao derruba a tela.
  Future<void> _consultar() async {
    if (_consultando || !mounted) return;
    _consultando = true;
    try {
      final info = await AppScope.api(context).whatsapp();
      if (!mounted) return;
      final acabouDeVincular = _pendente && info.vinculado;
      setState(() => _info = info);
      if (acabouDeVincular) {
        _pararSondagem();
        setState(() {
          _codigo = null;
          _codigoGeradoEm = null;
        });
        avisar(context, 'WhatsApp vinculado! Já pode mandar seus gastos.', icone: Icons.verified_rounded);
      }
    } catch (_) {
      // Sem rede por um instante: tenta de novo no proximo ciclo.
    } finally {
      _consultando = false;
    }
  }

  void _pararSondagem() {
    _sondagem?.cancel();
    _sondagem = null;
  }

  Future<void> _gerarCodigo() async {
    setState(() => _gerando = true);
    try {
      final codigo = await AppScope.api(context).gerarCodigoWhatsApp();
      if (!mounted) return;
      setState(() {
        _codigo = codigo;
        _codigoGeradoEm = DateTime.now();
        _expirou = false;
      });
      _pararSondagem();
      _sondagem = Timer.periodic(_intervaloSondagem, (_) {
        // Vinculou por outro caminho (puxar para recarregar, por exemplo).
        if (_codigo == null || (_info?.vinculado ?? false)) {
          _pararSondagem();
          return;
        }
        if (DateTime.now().isAfter(_codigo!.expiraEm)) {
          _aoExpirar();
          return;
        }
        _consultar();
      });
    } catch (e) {
      if (mounted) avisar(context, mensagemDeErro(e), tipo: TipoAviso.erro);
    } finally {
      if (mounted) setState(() => _gerando = false);
    }
  }

  void _aoExpirar() {
    _pararSondagem();
    if (!mounted || _expirou || _codigo == null) return;
    setState(() => _expirou = true);
  }

  Future<void> _desvincular() async {
    final telefone = _info?.telefone;
    final ok = await confirmar(
      context,
      titulo: 'Desvincular este número?',
      mensagem: 'As mensagens enviadas de ${telefone ?? 'este número'} deixam de virar lançamentos. '
          'Os lançamentos já feitos continuam. Você pode vincular de novo (este ou outro número) '
          'gerando um novo código.',
      acao: 'Desvincular',
    );
    if (!ok || !mounted) return;
    setState(() => _desvinculando = true);
    try {
      final api = AppScope.api(context);
      await api.desvincularWhatsApp();
      final info = await api.whatsapp();
      if (!mounted) return;
      setState(() {
        _info = info;
        _codigo = null;
        _codigoGeradoEm = null;
        _expirou = false;
      });
      avisar(context, 'Número desvinculado.');
    } catch (e) {
      if (mounted) avisar(context, mensagemDeErro(e), tipo: TipoAviso.erro);
    } finally {
      if (mounted) setState(() => _desvinculando = false);
    }
  }

  Future<void> _abrirWhatsApp(String link) async {
    try {
      final abriu = await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
      if (!abriu && mounted) avisar(context, 'Não deu para abrir o WhatsApp.', tipo: TipoAviso.erro);
    } catch (_) {
      if (mounted) avisar(context, 'Não deu para abrir o WhatsApp.', tipo: TipoAviso.erro);
    }
  }

  @override
  Widget build(BuildContext context) {
    final info = _info;
    return TelaInterna(
      titulo: 'WhatsApp',
      onRecarregar: _carregar,
      filhos: [
        if (_carregando && info == null)
          ..._esqueleto()
        else if (_erro != null && info == null)
          MensagemErro(
            mensagem: _erro!,
            onTentarDeNovo: () {
              setState(() => _carregando = true);
              _carregar();
            },
          )
        else if (info != null) ...[
          Entrada(child: _CartaoBot(info: info)),
          const SizedBox(height: Espaco.secao),
          const Entrada(indice: 1, child: TituloSecao('Seu número')),
          Entrada(
            indice: 1,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 420),
              switchInCurve: curvaSuave,
              switchOutCurve: Curves.easeIn,
              transitionBuilder: (filho, a) => FadeTransition(
                opacity: a,
                child: SizeTransition(sizeFactor: a, alignment: Alignment.topCenter, child: filho),
              ),
              child: _secaoVinculo(info),
            ),
          ),
          const SizedBox(height: Espaco.secao),
          const Entrada(indice: 2, child: TituloSecao('Como usar')),
          Entrada(indice: 2, child: _ComoUsar(categorias: _categorias)),
        ],
      ],
    );
  }

  List<Widget> _esqueleto() => const [
        Esqueleto(altura: 170, raio: 24),
        SizedBox(height: Espaco.secao),
        Esqueleto(largura: 120, altura: 18),
        SizedBox(height: 12),
        Esqueleto(altura: 240, raio: 24),
      ];

  Widget _secaoVinculo(InfoWhatsApp info) {
    if (info.vinculado) {
      return _CartaoVinculado(
        key: const ValueKey('vinculado'),
        telefone: info.telefone,
        desde: info.vinculadoEm,
        desvinculando: _desvinculando,
        onDesvincular: _desvincular,
      );
    }
    final codigo = _codigo;
    if (codigo != null && !_expirou) {
      return _CartaoCodigo(
        key: ValueKey('codigo-${codigo.codigo}'),
        codigo: codigo,
        geradoEm: _codigoGeradoEm ?? DateTime.now(),
        gerando: _gerando,
        onExpirou: _aoExpirar,
        onAbrirWhatsApp: codigo.link == null ? null : () => _abrirWhatsApp(codigo.link!),
        onGerarOutro: _gerarCodigo,
      );
    }
    return _CartaoGerar(
      key: ValueKey('gerar-$_expirou'),
      expirou: _expirou,
      gerando: _gerando,
      onGerar: _gerarCodigo,
    );
  }
}

// ---------------------------------------------------------------- bot

class _CartaoBot extends StatelessWidget {
  const _CartaoBot({required this.info});

  final InfoWhatsApp info;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final numero = info.numeroBot;
    final foraDoAr = info.statusBot == StatusBot.disconnected || info.statusBot == StatusBot.loggedOut;

    return Painel(
      padding: const EdgeInsets.all(20),
      gradiente: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [_verdeWhats.withValues(alpha: cores.escuro ? 0.20 : 0.16), cores.primaria.withValues(alpha: 0.08)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [_verdeWhats, _verdeWhats.withValues(alpha: 0.75)],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: _verdeWhats.withValues(alpha: 0.35),
                      blurRadius: 22,
                      spreadRadius: -6,
                      offset: const Offset(0, 8),
                    ),
                  ],
                  border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                ),
                child: const Icon(Icons.chat_rounded, color: Colors.white, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Bot do WhatsApp',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -0.4),
                    ),
                    const SizedBox(height: 6),
                    _PilulaStatus(status: info.statusBot),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Sobrescrito('Número do bot'),
          const SizedBox(height: 6),
          if (numero != null)
            Pressionavel(
              onTap: () {
                Clipboard.setData(ClipboardData(text: numero));
                avisar(context, 'Número copiado', icone: Icons.content_copy_rounded);
              },
              escala: 0.98,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      numero,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.6,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  Icon(Icons.content_copy_rounded, size: 18, color: cores.textoMudo),
                ],
              ),
            )
          else
            Text('Número não configurado', style: TextStyle(fontSize: 16, color: cores.textoMudo)),
          const SizedBox(height: 4),
          Text(
            'Mande seus gastos para este número, como numa conversa.',
            style: TextStyle(fontSize: 13, color: cores.textoMudo),
          ),
          if (foraDoAr) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cores.alerta.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: cores.alerta.withValues(alpha: 0.3)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.wifi_off_rounded, size: 18, color: cores.alerta),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'O bot está fora do ar agora — mensagens enviadas neste período podem não ser registradas. '
                      'Quem administra pode reconectá-lo pelo site.',
                      style: TextStyle(fontSize: 12.5, color: cores.texto),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Pilula "Bot conectado" com a bolinha (como o WhatsAppStatusIndicator do site).
class _PilulaStatus extends StatelessWidget {
  const _PilulaStatus({required this.status});

  final StatusBot status;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final (cor, modo) = switch (status) {
      StatusBot.connected => (cores.receita, _ModoPonto.onda),
      StatusBot.disconnected || StatusBot.loggedOut => (cores.perigo, _ModoPonto.fixo),
      _ => (cores.alerta, _ModoPonto.pulso),
    };
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.fromLTRB(9, 5, 11, 5),
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: cor.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _PontoPulsante(cor: cor, modo: modo),
          const SizedBox(width: 7),
          Text(status.rotulo, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: cor)),
        ],
      ),
    );
  }
}

enum _ModoPonto { onda, pulso, fixo }

/// Bolinha de status: "onda" se espalhando (ok), piscando (em andamento) ou parada.
class _PontoPulsante extends StatefulWidget {
  const _PontoPulsante({required this.cor, this.modo = _ModoPonto.onda, this.tamanho = 9});

  final Color cor;
  final _ModoPonto modo;
  final double tamanho;

  @override
  State<_PontoPulsante> createState() => _PontoPulsanteState();
}

class _PontoPulsanteState extends State<_PontoPulsante> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.tamanho;
    if (widget.modo == _ModoPonto.fixo || MediaQuery.of(context).disableAnimations) {
      return Container(width: t, height: t, decoration: BoxDecoration(color: widget.cor, shape: BoxShape.circle));
    }
    return SizedBox.square(
      dimension: t * 2,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final v = _c.value;
          if (widget.modo == _ModoPonto.pulso) {
            final alfa = 0.45 + 0.55 * (0.5 + 0.5 * math.cos(v * 2 * math.pi));
            return Center(
              child: Container(
                width: t,
                height: t,
                decoration: BoxDecoration(color: widget.cor.withValues(alpha: alfa), shape: BoxShape.circle),
              ),
            );
          }
          final onda = Curves.easeOut.transform(v);
          return Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: t * (1 + onda),
                height: t * (1 + onda),
                decoration: BoxDecoration(
                  color: widget.cor.withValues(alpha: 0.5 * (1 - onda)),
                  shape: BoxShape.circle,
                ),
              ),
              Container(width: t, height: t, decoration: BoxDecoration(color: widget.cor, shape: BoxShape.circle)),
            ],
          );
        },
      ),
    );
  }
}

// ------------------------------------------------------------- vinculo

class _CartaoVinculado extends StatelessWidget {
  const _CartaoVinculado({
    super.key,
    required this.telefone,
    required this.desde,
    required this.desvinculando,
    required this.onDesvincular,
  });

  final String? telefone;
  final DateTime? desde;
  final bool desvinculando;
  final VoidCallback onDesvincular;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Painel(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconeCategoria(icone: Icons.verified_rounded, cor: cores.receita, tamanho: 50),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Número vinculado', style: TextStyle(fontSize: 12.5, color: cores.textoMudo)),
                    const SizedBox(height: 2),
                    Text(
                      telefone ?? 'Número desconhecido',
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (desde != null)
                      Text('Desde ${dataCurta(desde!)}', style: TextStyle(fontSize: 12.5, color: cores.textoMudo)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Tudo o que você mandar deste número para o bot vira lançamento na sua conta.',
            style: TextStyle(fontSize: 13.5, color: cores.textoMudo, height: 1.35),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: desvinculando ? null : onDesvincular,
            style: OutlinedButton.styleFrom(
              foregroundColor: cores.perigo,
              side: BorderSide(color: cores.perigo.withValues(alpha: 0.4)),
            ),
            icon: desvinculando
                ? SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2, color: cores.perigo))
                : const Icon(Icons.link_off_rounded, size: 20),
            label: const Text('Desvincular'),
          ),
        ],
      ),
    );
  }
}

class _CartaoGerar extends StatelessWidget {
  const _CartaoGerar({super.key, required this.expirou, required this.gerando, required this.onGerar});

  final bool expirou;
  final bool gerando;
  final VoidCallback onGerar;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Painel(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Vincule seu número para o bot saber que os gastos que você manda são seus.',
            style: TextStyle(fontSize: 14, color: cores.textoMudo, height: 1.35),
          ),
          const SizedBox(height: 18),
          const _Passo(numero: 1, titulo: 'Gere um código', detalhe: 'Ele vale por 10 minutos.'),
          const _Passo(numero: 2, titulo: 'Mande pelo WhatsApp', detalhe: 'Envie só o código para o número do bot.'),
          const _Passo(numero: 3, titulo: 'Pronto', detalhe: 'A confirmação aparece aqui na hora.', ultimo: true),
          if (expirou) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: cores.perigo.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(Icons.timer_off_rounded, size: 18, color: cores.perigo),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Código expirado. Gere um novo.',
                      style: TextStyle(fontSize: 13, color: cores.perigo, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),
          BotaoPrincipal(
            rotulo: expirou ? 'Gerar novo código' : 'Gerar código',
            icone: Icons.key_rounded,
            carregando: gerando,
            onTap: onGerar,
          ),
        ],
      ),
    );
  }
}

class _Passo extends StatelessWidget {
  const _Passo({required this.numero, required this.titulo, required this.detalhe, this.ultimo = false});

  final int numero;
  final String titulo;
  final String detalhe;
  final bool ultimo;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: cores.primaria.withValues(alpha: 0.14),
                  border: Border.all(color: cores.primaria.withValues(alpha: 0.35)),
                ),
                child: Text(
                  '$numero',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: cores.primaria),
                ),
              ),
              if (!ultimo)
                Expanded(
                  child: Container(
                    width: 2,
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    decoration: BoxDecoration(
                      color: cores.primaria.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 4, bottom: ultimo ? 0 : 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(titulo, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
                  const SizedBox(height: 2),
                  Text(detalhe, style: TextStyle(fontSize: 12.5, color: cores.textoMudo)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CartaoCodigo extends StatefulWidget {
  const _CartaoCodigo({
    super.key,
    required this.codigo,
    required this.geradoEm,
    required this.gerando,
    required this.onExpirou,
    required this.onAbrirWhatsApp,
    required this.onGerarOutro,
  });

  final CodigoWhatsApp codigo;
  final DateTime geradoEm;
  final bool gerando;
  final VoidCallback onExpirou;
  final VoidCallback? onAbrirWhatsApp;
  final VoidCallback onGerarOutro;

  @override
  State<_CartaoCodigo> createState() => _CartaoCodigoState();
}

class _CartaoCodigoState extends State<_CartaoCodigo> {
  bool _mostrarQr = false;

  void _copiar() {
    Clipboard.setData(ClipboardData(text: widget.codigo.codigo));
    avisar(context, 'Código copiado', icone: Icons.content_copy_rounded);
  }

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final link = widget.codigo.link;
    return Painel(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(child: Sobrescrito('Seu código')),
          const SizedBox(height: 14),
          Semantics(
            button: true,
            label: 'Código ${widget.codigo.codigo.split('').join(' ')}. Toque para copiar.',
            child: Pressionavel(
              onTap: _copiar,
              escala: 0.97,
              child: _DigitosCodigo(codigo: widget.codigo.codigo),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.touch_app_rounded, size: 14, color: cores.textoMudo),
              const SizedBox(width: 4),
              Text('Toque para copiar', style: TextStyle(fontSize: 12, color: cores.textoMudo)),
            ],
          ),
          const SizedBox(height: 18),
          _Contagem(inicio: widget.geradoEm, fim: widget.codigo.expiraEm, onExpirou: widget.onExpirou),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              color: cores.primaria.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                _PontoPulsante(cor: cores.primaria, modo: _ModoPonto.onda, tamanho: 8),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    link != null
                        ? 'Esperando sua mensagem… Abra o WhatsApp e só toque em enviar.'
                        : 'Esperando sua mensagem… Mande só este código para o número do bot.',
                    style: TextStyle(fontSize: 12.5, color: cores.texto),
                  ),
                ),
              ],
            ),
          ),
          if (link != null) ...[
            const SizedBox(height: 16),
            _BotaoWhatsApp(onTap: widget.onAbrirWhatsApp),
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: () => setState(() => _mostrarQr = !_mostrarQr),
              icon: Icon(_mostrarQr ? Icons.expand_less_rounded : Icons.qr_code_2_rounded, size: 20),
              label: Text(_mostrarQr ? 'Esconder QR code' : 'WhatsApp em outro aparelho? Mostrar QR code'),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 360),
              curve: curvaSuave,
              alignment: Alignment.topCenter,
              child: _mostrarQr
                  ? Padding(
                      padding: const EdgeInsets.only(top: 6, bottom: 4),
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: cores.sombraCard,
                            ),
                            child: QrImageView(
                              data: link,
                              size: 188,
                              padding: EdgeInsets.zero,
                              backgroundColor: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Aponte a câmera do celular com o WhatsApp: a conversa abre com o código já digitado.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12.5, color: cores.textoMudo),
                          ),
                        ],
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ] else
            const SizedBox(height: 8),
          TextButton(
            onPressed: widget.gerando ? null : widget.onGerarOutro,
            child: Text(widget.gerando ? 'Gerando…' : 'Gerar outro código'),
          ),
        ],
      ),
    );
  }
}

/// Os 6 digitos em caixinhas, aparecendo um a um.
class _DigitosCodigo extends StatelessWidget {
  const _DigitosCodigo({required this.codigo});

  final String codigo;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final digitos = codigo.split('');
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < digitos.length; i++) ...[
          if (i > 0) SizedBox(width: i == digitos.length ~/ 2 ? 14 : 7),
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 50),
              child: AspectRatio(
                aspectRatio: 0.78,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: Duration(milliseconds: 420 + i * 70),
                  curve: Interval(i * 70 / (420 + i * 70), 1, curve: Curves.easeOutBack),
                  builder: (context, t, filho) => Opacity(
                    opacity: t.clamp(0, 1).toDouble(),
                    child: Transform.translate(offset: Offset(0, (1 - t) * 12), child: filho),
                  ),
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: cores.escuro ? Colors.white.withValues(alpha: 0.05) : cores.card,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: cores.primaria.withValues(alpha: 0.45), width: 1.5),
                      boxShadow: cores.brilho(0.35),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        digitos[i],
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          color: cores.texto,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// "Expira em 9:42" com uma barra que vai encolhendo.
class _Contagem extends StatefulWidget {
  const _Contagem({required this.inicio, required this.fim, required this.onExpirou});

  final DateTime inicio;
  final DateTime fim;
  final VoidCallback onExpirou;

  @override
  State<_Contagem> createState() => _ContagemState();
}

class _ContagemState extends State<_Contagem> {
  Timer? _relogio;
  bool _avisou = false;

  @override
  void initState() {
    super.initState();
    _relogio = Timer.periodic(const Duration(seconds: 1), (_) => _tique());
  }

  void _tique() {
    if (!mounted) return;
    if (!DateTime.now().isBefore(widget.fim)) {
      _relogio?.cancel();
      if (!_avisou) {
        _avisou = true;
        widget.onExpirou();
      }
      return;
    }
    setState(() {});
  }

  @override
  void dispose() {
    _relogio?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final agora = DateTime.now();
    final restante = widget.fim.difference(agora);
    final total = widget.fim.difference(widget.inicio);
    final fracao = total.inMilliseconds <= 0
        ? 0.0
        : (restante.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0).toDouble();
    final segundos = math.max(0, restante.inSeconds);
    final texto = '${segundos ~/ 60}:${(segundos % 60).toString().padLeft(2, '0')}';
    final acabando = segundos <= 60;
    final cor = acabando ? cores.alerta : cores.primaria;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(Icons.hourglass_bottom_rounded, size: 16, color: cor),
            const SizedBox(width: 6),
            Text('Expira em ', style: TextStyle(fontSize: 13, color: cores.textoMudo)),
            Text(
              texto,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: acabando ? cores.alerta : cores.texto,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: SizedBox(
            height: 6,
            child: Stack(
              children: [
                Positioned.fill(child: ColoredBox(color: cores.escuro ? Colors.white.withValues(alpha: 0.06) : cores.mudo)),
                TweenAnimationBuilder<double>(
                  tween: Tween(end: fracao),
                  duration: const Duration(milliseconds: 900),
                  curve: Curves.linear,
                  builder: (context, v, _) => FractionallySizedBox(
                    widthFactor: v,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: acabando
                            ? LinearGradient(colors: [cores.alerta, cores.alerta.withValues(alpha: 0.7)])
                            : cores.degrade,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _BotaoWhatsApp extends StatelessWidget {
  const _BotaoWhatsApp({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Pressionavel(
      onTap: onTap,
      child: Container(
        height: 54,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: _verdeWhats,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
          boxShadow: [
            BoxShadow(
              color: _verdeWhats.withValues(alpha: 0.35),
              blurRadius: 24,
              spreadRadius: -8,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.send_rounded, color: Colors.white, size: 20),
            SizedBox(width: 8),
            Text('Abrir no WhatsApp', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ como usar

/// Exemplos reais do que o bot entende (src/lib/whatsapp/replyTemplates.ts
/// buildHelpMessage + testes do parser).
const _exemplosLancar = [
  'Paguei 58,90 no mercado',
  'Gastei 30 de uber ontem',
  'Recebi 1500 de salário',
  'Gastei 45 no ifood',
];

const _exemplosCartao = [
  'Gastei 90 no mercado no Nubank',
  'Comprei uma tv de 1200 no Nubank em 10x',
  'Celular 12x de 99,90 no crédito',
];

const _comandos = [
  ('desfazer', 'Apaga o último lançamento que você mandou'),
  ('saldo', 'Entradas, saídas e saldo do mês'),
  ('resumo', 'Saldo, onde mais gastou e orçamentos'),
  ('quanto gastei com mercado', 'Total de uma categoria no mês'),
  ('fatura do nubank', 'Faturas dos cartões (ou só "fatura")'),
  ('saldo mês passado', 'Qualquer comando vale para o mês passado'),
  ('ajuda', 'O bot responde com esta lista'),
];

class _ComoUsar extends StatelessWidget {
  const _ComoUsar({required this.categorias});

  final List<Categoria> categorias;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final brilho = Theme.of(context).brightness;

    Widget grupo(String titulo, IconData icone, String detalhe, List<Widget> filhos) => Painel(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconeCategoria(icone: icone, cor: cores.primaria, tamanho: 36),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(titulo, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                        Text(detalhe, style: TextStyle(fontSize: 12.5, color: cores.textoMudo)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ...filhos,
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        grupo(
          'Lançar um gasto ou receita',
          Icons.edit_note_rounded,
          'Escreva do seu jeito: valor, o que foi e quando.',
          [for (final e in _exemplosLancar) _Balao(texto: e)],
        ),
        const SizedBox(height: 12),
        grupo(
          'No cartão e parcelado',
          Icons.credit_card_rounded,
          'Diga o nome do cartão e em quantas vezes.',
          [for (final e in _exemplosCartao) _Balao(texto: e)],
        ),
        const SizedBox(height: 12),
        grupo(
          'Comandos',
          Icons.terminal_rounded,
          'Mande só a palavra, sem mais nada.',
          [
            for (final (comando, descricao) in _comandos)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(descricao, style: TextStyle(fontSize: 12.5, color: cores.textoMudo, height: 1.3)),
                    ),
                    const SizedBox(width: 10),
                    Flexible(child: _Balao(texto: comando, compacto: true)),
                  ],
                ),
              ),
          ],
        ),
        if (categorias.isNotEmpty) ...[
          const SizedBox(height: 12),
          Painel(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Sobrescrito('Categorias que o bot reconhece'),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final c in categorias)
                      Container(
                        padding: const EdgeInsets.fromLTRB(6, 5, 10, 5),
                        decoration: BoxDecoration(
                          color: corDaChave(c.cor, brilho).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(iconeDaChave(c.icone), size: 14, color: corDaChave(c.cor, brilho)),
                            const SizedBox(width: 5),
                            Text(c.nome, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500)),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'Sem palavra conhecida, o lançamento vai para "Outros" — dá para ajustar depois.',
                  style: TextStyle(fontSize: 12, color: cores.textoMudo),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Mensagem "enviada" no estilo do WhatsApp; tocar copia o texto.
class _Balao extends StatelessWidget {
  const _Balao({required this.texto, this.compacto = false});

  final String texto;
  final bool compacto;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Align(
      alignment: Alignment.centerRight,
      child: Padding(
        padding: EdgeInsets.only(bottom: compacto ? 0 : 8, left: compacto ? 0 : 36),
        child: Pressionavel(
          onTap: () {
            Clipboard.setData(ClipboardData(text: texto));
            avisar(context, 'Copiado: "$texto"', icone: Icons.content_copy_rounded);
          },
          escala: 0.95,
          child: Container(
            padding: EdgeInsets.fromLTRB(12, compacto ? 7 : 9, 10, compacto ? 7 : 8),
            decoration: BoxDecoration(
              color: _verdeWhats.withValues(alpha: cores.escuro ? 0.18 : 0.16),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
                bottomLeft: Radius.circular(16),
                bottomRight: Radius.circular(4),
              ),
              border: Border.all(color: _verdeWhats.withValues(alpha: 0.25)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Flexible(
                  child: Text(
                    texto,
                    style: TextStyle(
                      fontSize: compacto ? 13 : 14,
                      fontWeight: compacto ? FontWeight.w600 : FontWeight.w500,
                      color: cores.texto,
                    ),
                  ),
                ),
                if (!compacto) ...[
                  const SizedBox(width: 6),
                  Icon(Icons.done_all_rounded, size: 14, color: cores.textoMudo),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
