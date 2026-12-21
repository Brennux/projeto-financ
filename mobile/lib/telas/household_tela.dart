import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../auth/auth_controller.dart';
import '../ui/formatos.dart';
import '../ui/tema.dart';
import '../widgets/comuns.dart';
import '../widgets/visual.dart';
import 'login_tela.dart';

/// Household: nome, quem faz parte e convite por link (7 dias, uso unico).
/// Espelha settings/household + CreateInviteButton no site.
class HouseholdTela extends StatefulWidget {
  const HouseholdTela({super.key});

  @override
  State<HouseholdTela> createState() => _HouseholdTelaState();
}

class _HouseholdTelaState extends State<HouseholdTela> {
  Household? _household;
  String? _erro;
  bool _carregando = true;

  Convite? _convite;
  bool _gerandoConvite = false;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    try {
      final household = await AppScope.api(context).household();
      if (!mounted) return;
      setState(() {
        _household = household;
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

  Future<void> _gerarConvite() async {
    setState(() => _gerandoConvite = true);
    try {
      final convite = await AppScope.api(context).criarConvite();
      if (!mounted) return;
      setState(() => _convite = convite);
      HapticFeedback.mediumImpact();
    } catch (e) {
      if (mounted) avisar(context, mensagemDeErro(e), tipo: TipoAviso.erro);
    } finally {
      if (mounted) setState(() => _gerandoConvite = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final household = _household;
    return TelaInterna(
      titulo: 'Household',
      onRecarregar: _carregar,
      filhos: [
        if (_carregando && household == null)
          ..._esqueleto()
        else if (_erro != null && household == null)
          MensagemErro(
            mensagem: _erro!,
            onTentarDeNovo: () {
              setState(() => _carregando = true);
              _carregar();
            },
          )
        else if (household != null) ...[
          Entrada(child: _CartaoCasa(household: household)),
          const SizedBox(height: Espaco.secao),
          Entrada(
            indice: 1,
            child: TituloSecao(
              household.membros.length == 1 ? 'Membro' : 'Membros · ${household.membros.length}',
            ),
          ),
          Entrada(
            indice: 1,
            child: Painel(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: [
                  for (var i = 0; i < household.membros.length; i++) ...[
                    if (i > 0) const Divider(indent: 72, endIndent: 16),
                    Entrada(indice: i + 1, child: _LinhaMembro(membro: household.membros[i])),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: Espaco.secao),
          const Entrada(indice: 2, child: TituloSecao('Convidar alguém')),
          Entrada(
            indice: 2,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 420),
              switchInCurve: curvaSuave,
              switchOutCurve: Curves.easeIn,
              transitionBuilder: (filho, a) => FadeTransition(
                opacity: a,
                child: SizeTransition(sizeFactor: a, alignment: Alignment.topCenter, child: filho),
              ),
              child: _convite == null
                  ? _CartaoConvidar(
                      key: const ValueKey('convidar'),
                      gerando: _gerandoConvite,
                      onGerar: _gerarConvite,
                    )
                  : _CartaoConvite(
                      key: ValueKey(_convite!.url),
                      convite: _convite!,
                      nomeCasa: household.nome,
                      gerando: _gerandoConvite,
                      onGerarOutro: _gerarConvite,
                    ),
            ),
          ),
        ],
      ],
    );
  }

  List<Widget> _esqueleto() => [
        const Esqueleto(altura: 150, raio: 24),
        const SizedBox(height: Espaco.secao),
        const Esqueleto(largura: 110, altura: 18),
        const SizedBox(height: 12),
        for (var i = 0; i < 2; i++)
          const Padding(padding: EdgeInsets.only(bottom: 10), child: Esqueleto(altura: 64, raio: 18)),
        const SizedBox(height: 16),
        const Esqueleto(altura: 160, raio: 24),
      ];
}

/// Cabecalho: icone, nome do household e os avatares empilhados.
class _CartaoCasa extends StatelessWidget {
  const _CartaoCasa({required this.household});

  final Household household;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final membros = household.membros;
    final visiveis = membros.take(4).toList();
    final total = membros.length;

    return Painel(
      padding: const EdgeInsets.all(20),
      gradiente: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [cores.primaria.withValues(alpha: 0.22), cores.primaria2.withValues(alpha: 0.10)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: cores.degrade,
                  boxShadow: cores.brilho(),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
                ),
                child: Icon(Icons.home_rounded, color: cores.textoPrimaria, size: 26),
              ),
              const Spacer(),
              // Avatares sobrepostos (como nos apps de conta conjunta).
              SizedBox(
                height: 38,
                width: 38 + (visiveis.length - 1) * 24.0 + (total > visiveis.length ? 24 : 0),
                child: Stack(
                  children: [
                    for (var i = 0; i < visiveis.length; i++)
                      Positioned(
                        left: i * 24.0,
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: cores.card, width: 2),
                          ),
                          child: Avatar(nome: visiveis[i].nome, tamanho: 34),
                        ),
                      ),
                    if (total > visiveis.length)
                      Positioned(
                        left: visiveis.length * 24.0,
                        child: Container(
                          width: 38,
                          height: 38,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: cores.mudo,
                            border: Border.all(color: cores.card, width: 2),
                          ),
                          child: Text(
                            '+${total - visiveis.length}',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: cores.textoMudo),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Sobrescrito('Seu household'),
          const SizedBox(height: 4),
          Text(
            household.nome,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.8, height: 1.15),
          ),
          const SizedBox(height: 6),
          Text(
            total == 1
                ? 'Só você por enquanto — convide alguém para dividir as contas.'
                : '$total pessoas veem e lançam os mesmos gastos.',
            style: TextStyle(fontSize: 13.5, color: cores.textoMudo),
          ),
        ],
      ),
    );
  }
}

class _LinhaMembro extends StatelessWidget {
  const _LinhaMembro({required this.membro});

  final Membro membro;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Avatar(nome: membro.nome, tamanho: 44),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        membro.nome,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                      ),
                    ),
                    if (membro.voce) ...[
                      const SizedBox(width: 8),
                      Selo(texto: 'Você', cor: cores.primaria),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  membro.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: cores.textoMudo),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CartaoConvidar extends StatelessWidget {
  const _CartaoConvidar({super.key, required this.gerando, required this.onGerar});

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
          Row(
            children: [
              IconeCategoria(icone: Icons.person_add_alt_1_rounded, cor: cores.primaria, tamanho: 46),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  'Gere um link e mande para quem vai dividir as contas com você.',
                  style: TextStyle(fontSize: 14, color: cores.textoMudo, height: 1.35),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const _Validade(),
          const SizedBox(height: 18),
          BotaoPrincipal(
            rotulo: 'Convidar alguém',
            icone: Icons.link_rounded,
            carregando: gerando,
            onTap: onGerar,
          ),
        ],
      ),
    );
  }
}

/// Validade (7 dias) e uso unico, em duas pilulas.
class _Validade extends StatelessWidget {
  const _Validade({this.expiraEm});

  final DateTime? expiraEm;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final validade = expiraEm == null ? 'Vale por 7 dias' : 'Vale até ${dataCurtaSemAno(expiraEm!)}';
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        Selo(texto: validade, cor: cores.textoMudo, icone: Icons.schedule_rounded),
        Selo(texto: 'Uso único', cor: cores.textoMudo, icone: Icons.looks_one_rounded),
      ],
    );
  }
}

class _CartaoConvite extends StatefulWidget {
  const _CartaoConvite({
    super.key,
    required this.convite,
    required this.nomeCasa,
    required this.gerando,
    required this.onGerarOutro,
  });

  final Convite convite;
  final String nomeCasa;
  final bool gerando;
  final VoidCallback onGerarOutro;

  @override
  State<_CartaoConvite> createState() => _CartaoConviteState();
}

class _CartaoConviteState extends State<_CartaoConvite> {
  bool _copiado = false;
  Timer? _voltaIcone;

  @override
  void dispose() {
    _voltaIcone?.cancel();
    super.dispose();
  }

  void _copiar() {
    Clipboard.setData(ClipboardData(text: widget.convite.url));
    avisar(context, 'Link copiado', icone: Icons.content_copy_rounded);
    setState(() => _copiado = true);
    _voltaIcone?.cancel();
    _voltaIcone = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copiado = false);
    });
  }

  Future<void> _compartilhar() async {
    final texto = 'Entre no household "${widget.nomeCasa}" no Financ para dividirmos as contas: ${widget.convite.url}';
    try {
      await Share.share(texto, subject: 'Convite para o Financ');
    } catch (_) {
      if (mounted) avisar(context, 'Não deu para compartilhar. Copie o link.', tipo: TipoAviso.erro);
    }
  }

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
              IconeCategoria(icone: Icons.mark_email_read_rounded, cor: cores.receita, tamanho: 46),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Convite pronto',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, letterSpacing: -0.2),
                    ),
                    const SizedBox(height: 2),
                    Text('Mande este link para a pessoa.', style: TextStyle(fontSize: 13, color: cores.textoMudo)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Link: toque copia.
          Pressionavel(
            onTap: _copiar,
            escala: 0.98,
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
              decoration: BoxDecoration(
                color: cores.escuro ? Colors.white.withValues(alpha: 0.045) : cores.mudo.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: cores.primaria.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  Icon(Icons.link_rounded, size: 18, color: cores.primaria),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.convite.url,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: cores.texto, fontWeight: FontWeight.w500, height: 1.3),
                    ),
                  ),
                  const SizedBox(width: 8),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    transitionBuilder: (filho, a) => ScaleTransition(scale: a, child: filho),
                    child: Icon(
                      _copiado ? Icons.check_rounded : Icons.content_copy_rounded,
                      key: ValueKey(_copiado),
                      size: 18,
                      color: _copiado ? cores.receita : cores.textoMudo,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          _Validade(expiraEm: widget.convite.expiraEm),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _copiar,
                  icon: Icon(_copiado ? Icons.check_rounded : Icons.content_copy_rounded, size: 18),
                  label: Text(_copiado ? 'Copiado' : 'Copiar'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _BotaoDegrade(rotulo: 'Compartilhar', icone: Icons.ios_share_rounded, onTap: _compartilhar),
              ),
            ],
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: widget.gerando ? null : widget.onGerarOutro,
            child: Text(widget.gerando ? 'Gerando…' : 'Gerar outro link'),
          ),
          Text(
            'Quem entrar pelo link passa a ver e lançar os gastos deste household.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: cores.textoMudo),
          ),
        ],
      ),
    );
  }
}

/// Botao menor com o degrade da paleta (do lado do "Copiar").
class _BotaoDegrade extends StatelessWidget {
  const _BotaoDegrade({required this.rotulo, required this.icone, required this.onTap});

  final String rotulo;
  final IconData icone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Pressionavel(
      onTap: onTap,
      child: Container(
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: cores.degrade,
          borderRadius: BorderRadius.circular(16),
          boxShadow: cores.brilho(0.8),
          border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icone, size: 18, color: cores.textoPrimaria),
            const SizedBox(width: 8),
            Text(rotulo, style: TextStyle(color: cores.textoPrimaria, fontWeight: FontWeight.w700, fontSize: 15)),
          ],
        ),
      ),
    );
  }
}
