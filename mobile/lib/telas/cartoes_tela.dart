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
import 'login_tela.dart' show BotaoPrincipal;

/// Aba Cartoes: todos os cartoes com fatura, limite e parcelas futuras.
class CartoesTela extends StatefulWidget {
  const CartoesTela({super.key, required this.versao, required this.onAbrirCartao, required this.onMudou});

  final int versao;
  final ValueChanged<String> onAbrirCartao;
  final VoidCallback onMudou;

  @override
  State<CartoesTela> createState() => _CartoesTelaState();
}

class _CartoesTelaState extends State<CartoesTela> {
  List<ResumoCartao>? _cartoes;
  String? _erro;
  bool _verArquivados = false;
  int _atual = 0;
  late final PageController _paginas = PageController(initialPage: _atual);

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void didUpdateWidget(CartoesTela antigo) {
    super.didUpdateWidget(antigo);
    if (antigo.versao != widget.versao) _carregar();
  }

  @override
  void dispose() {
    _paginas.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    try {
      final cartoes = await AppScope.api(context).resumoCartoes();
      if (mounted) {
        setState(() {
          _cartoes = cartoes;
          _erro = null;
          final ativos = cartoes.where((c) => c.ativo).length;
          if (_atual >= ativos) _atual = ativos == 0 ? 0 : ativos - 1;
        });
      }
    } catch (e) {
      if (mounted && e is! NaoAutenticadoException) setState(() => _erro = mensagemDeErro(e));
    }
  }

  Future<void> _novo() async {
    if (await abrirFormCartao(context) && mounted) {
      await _carregar();
      widget.onMudou();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final cartoes = _cartoes;
    final ativos = cartoes?.where((c) => c.ativo).toList() ?? const <ResumoCartao>[];
    final arquivados = cartoes?.where((c) => !c.ativo).toList() ?? const <ResumoCartao>[];
    final totalFaturas = ativos.fold<double>(0, (s, c) => s + c.fatura.total);
    final totalLimite = ativos.fold<double>(0, (s, c) => s + (c.limite ?? 0));
    final totalDisponivel = ativos.fold<double>(0, (s, c) => s + (c.limiteDisponivel ?? 0));
    final largura = MediaQuery.sizeOf(context).width;

    Widget margem(Widget filho) =>
        Padding(padding: const EdgeInsets.symmetric(horizontal: Espaco.margem), child: filho);

    return RefreshIndicator(
      edgeOffset: MediaQuery.of(context).padding.top,
      onRefresh: _carregar,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        padding: const EdgeInsets.only(bottom: 130),
        children: [
          CabecalhoTela(
            titulo: 'Cartões',
            voltar: false,
            acoes: [BotaoIcone(icone: Icons.add_card_rounded, dica: 'Novo cartão', onTap: _novo)],
          ),
          const SizedBox(height: Espaco.topo),
          if (_erro != null && cartoes == null)
            margem(MensagemErro(mensagem: _erro!, onTentarDeNovo: _carregar))
          else if (cartoes == null)
            margem(const Column(children: [
              Esqueleto(altura: 76, raio: 24),
              SizedBox(height: Espaco.secao),
              AspectRatio(aspectRatio: proporcaoCartao, child: Esqueleto(raio: 22)),
            ]))
          else if (ativos.isEmpty && arquivados.isEmpty)
            margem(EstadoVazio(
              icone: Icons.credit_card_rounded,
              mensagem: 'Nenhum cartão cadastrado',
              detalhe: 'Cadastre o dia de fechamento e de vencimento: as compras e parcelas caem na fatura certa.',
              acao: SizedBox(width: 220, child: BotaoPrincipal(rotulo: 'Novo cartão', icone: Icons.add_rounded, onTap: _novo)),
            ))
          else ...[
            if (ativos.isNotEmpty) ...[
              Entrada(
                child: margem(Painel(
                  child: Row(
                    children: [
                      Expanded(child: _Numero(rotulo: 'Total em faturas', valor: totalFaturas)),
                      Container(width: 1, height: 36, color: cores.borda),
                      const SizedBox(width: 16),
                      Expanded(
                        child: totalLimite > 0
                            ? _Numero(rotulo: 'Limite disponível', valor: totalDisponivel, cor: cores.receita)
                            : _Numero(rotulo: 'Cartões ativos', texto: '${ativos.length}'),
                      ),
                    ],
                  ),
                )),
              ),
              const SizedBox(height: Espaco.secao),
              Entrada(
                indice: 1,
                child: SizedBox(
                  height: (largura - 2 * Espaco.margem) / proporcaoCartao,
                  child: PageView.builder(
                    controller: _paginas,
                    itemCount: ativos.length,
                    onPageChanged: (i) {
                      HapticFeedback.selectionClick();
                      setState(() => _atual = i);
                    },
                    itemBuilder: (context, i) {
                      final c = ativos[i];
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: Espaco.margem),
                        child: Pressionavel(
                          escala: 0.98,
                          onTap: () => widget.onAbrirCartao(c.id),
                          child: Hero(
                            tag: 'cartao-${c.id}',
                            child: CartaoCredito(
                              nome: c.nome,
                              cor: c.cor,
                              rotuloDestaque: '${c.aPagar != null ? 'A pagar' : 'Fatura'} · ${mesCurto(c.fatura.mes).toLowerCase()}',
                              destaque: ValorMonetario(
                                valor: c.fatura.total,
                                estilo: const TextStyle(
                                    fontSize: 28, fontWeight: FontWeight.w700, letterSpacing: -0.8, color: Colors.white),
                              ),
                              rodape: prazoDaFatura(c.fatura),
                              selo: SeloFatura(status: c.fatura.status),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              if (ativos.length > 1) ...[
                const SizedBox(height: 14),
                _Pontos(total: ativos.length, atual: _atual.clamp(0, ativos.length - 1)),
              ],
              const SizedBox(height: Espaco.secao - 8),
              Entrada(
                indice: 2,
                child: margem(AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: _DetalhesDoCartao(
                    key: ValueKey(ativos[_atual.clamp(0, ativos.length - 1)].id),
                    cartao: ativos[_atual.clamp(0, ativos.length - 1)],
                    onAbrir: () => widget.onAbrirCartao(ativos[_atual.clamp(0, ativos.length - 1)].id),
                  ),
                )),
              ),
            ],
            if (arquivados.isNotEmpty) ...[
              const SizedBox(height: Espaco.secao),
              margem(Pressionavel(
                onTap: () => setState(() => _verArquivados = !_verArquivados),
                child: Row(
                  children: [
                    Expanded(child: Text('Arquivados', style: Theme.of(context).textTheme.titleMedium)),
                    Text('${arquivados.length}', style: TextStyle(color: cores.textoMudo, fontWeight: FontWeight.w600)),
                    AnimatedRotation(
                      turns: _verArquivados ? 0.5 : 0,
                      duration: const Duration(milliseconds: 250),
                      child: Icon(Icons.expand_more_rounded, color: cores.textoMudo),
                    ),
                  ],
                ),
              )),
              AnimatedSize(
                duration: const Duration(milliseconds: 350),
                curve: curvaSuave,
                child: _verArquivados
                    ? margem(Padding(
                        padding: const EdgeInsets.only(top: Espaco.titulo),
                        child: Painel(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Column(
                            children: [
                              for (final c in arquivados)
                                ListTile(
                                  onTap: () => widget.onAbrirCartao(c.id),
                                  leading: Container(
                                    width: 36,
                                    height: 24,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(5),
                                      color: corDaChave(c.cor, Theme.of(context).brightness).withValues(alpha: 0.5),
                                    ),
                                  ),
                                  title: Text(c.nome, style: const TextStyle(fontWeight: FontWeight.w600)),
                                  trailing: Icon(Icons.chevron_right_rounded, color: cores.textoMudo),
                                ),
                            ],
                          ),
                        ),
                      ))
                    : const SizedBox(width: double.infinity),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _Numero extends StatelessWidget {
  const _Numero({required this.rotulo, this.valor, this.texto, this.cor});

  final String rotulo;
  final double? valor;
  final String? texto;
  final Color? cor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(rotulo, style: TextStyle(fontSize: 12, color: context.cores.textoMudo)),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: valor != null
              ? ValorMonetario(
                  valor: valor!,
                  cor: cor,
                  estilo: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.5),
                )
              : Text(texto ?? '', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        ),
      ],
    );
  }
}

/// Indicador de página do carrossel.
class _Pontos extends StatelessWidget {
  const _Pontos({required this.total, required this.atual});

  final int total;
  final int atual;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < total; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: curvaSuave,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == atual ? 18 : 6,
            height: 6,
            decoration: BoxDecoration(
              color: i == atual ? cores.primaria : cores.textoMudo.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(99),
            ),
          ),
      ],
    );
  }
}

/// Limite e números do cartão selecionado no carrossel.
class _DetalhesDoCartao extends StatelessWidget {
  const _DetalhesDoCartao({super.key, required this.cartao, required this.onAbrir});

  final ResumoCartao cartao;
  final VoidCallback onAbrir;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final c = cartao;
    final usado = c.limite == null || c.limite == 0 ? null : (c.limiteUsado / c.limite!).clamp(0.0, 1.0);
    final corUso = usado == null
        ? cores.primaria
        : usado >= 0.9
            ? cores.perigo
            : usado >= 0.7
                ? cores.alerta
                : cores.receita;

    Widget linha(String rotulo, String valor) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(
            children: [
              Expanded(child: Text(rotulo, style: TextStyle(fontSize: 14, color: cores.textoMudo))),
              Text(valor, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            ],
          ),
        );

    return Painel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (usado != null) ...[
            Row(
              children: [
                Expanded(child: Text('Limite usado', style: TextStyle(fontSize: 14, color: cores.textoMudo))),
                Text(
                  '${valorVisivel(context, c.limiteUsado)} de ${valorVisivel(context, c.limite!)}',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: usado),
              duration: const Duration(milliseconds: 900),
              curve: curvaSuave,
              builder: (context, v, _) => ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: v,
                  minHeight: 6,
                  color: corUso,
                  backgroundColor: corUso.withValues(alpha: 0.14),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (c.aPagar != null) linha('Fatura atual', valorVisivel(context, c.faturaAtual.total)),
          if (c.comprometido > 0) linha('Próximas faturas', valorVisivel(context, c.comprometido)),
          linha('Fecha · vence', 'dia ${dia2(c.diaFechamento)} · dia ${dia2(c.diaVencimento)}'),
          const SizedBox(height: 8),
          Divider(height: 1, color: cores.borda),
          Pressionavel(
            onTap: onAbrir,
            child: Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('Ver fatura e lançamentos',
                      style: TextStyle(color: cores.primaria, fontWeight: FontWeight.w600, fontSize: 14)),
                  Icon(Icons.chevron_right_rounded, size: 20, color: cores.primaria),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// --------------------------------------------------------------- formulario

/// Cria ou edita um cartao numa folha com previa ao vivo. Devolve true se salvou.
Future<bool> abrirFormCartao(BuildContext context, [ResumoCartao? cartao]) async {
  final salvou = await abrirFolha<bool>(
    context,
    titulo: cartao == null ? 'Novo cartão' : 'Editar cartão',
    corpo: (_) => _FormCartao(cartao: cartao),
  );
  return salvou ?? false;
}

class _FormCartao extends StatefulWidget {
  const _FormCartao({this.cartao});

  final ResumoCartao? cartao;

  @override
  State<_FormCartao> createState() => _FormCartaoState();
}

class _FormCartaoState extends State<_FormCartao> {
  late final _nome = TextEditingController(text: widget.cartao?.nome ?? '');
  late final _limite = TextEditingController(
    text: widget.cartao?.limite == null ? '' : valorParaCampo(widget.cartao!.limite!),
  );
  late String _cor = widget.cartao?.cor ?? 'violeta';
  late int _fechamento = widget.cartao?.diaFechamento ?? 3;
  late int _vencimento = widget.cartao?.diaVencimento ?? 10;
  bool _salvando = false;
  String? _erro;

  @override
  void dispose() {
    _nome.dispose();
    _limite.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    final nome = _nome.text.trim();
    final limiteTexto = _limite.text.trim();
    final limite = limiteTexto.isEmpty ? null : lerValor(limiteTexto);
    String? erro;
    if (nome.isEmpty) {
      erro = 'Dê um nome ao cartão.';
    } else if (nome.length > 30) {
      erro = 'Use no máximo 30 caracteres no nome.';
    } else if (limiteTexto.isNotEmpty && limite == null) {
      erro = 'Limite inválido.';
    } else if (_fechamento == _vencimento) {
      erro = 'O vencimento precisa ser num dia diferente do fechamento.';
    }
    if (erro != null) {
      HapticFeedback.heavyImpact();
      setState(() => _erro = erro);
      return;
    }

    setState(() {
      _salvando = true;
      _erro = null;
    });
    try {
      await AppScope.api(context).salvarCartao(
        widget.cartao?.id,
        nome: nome,
        cor: _cor,
        limite: limite,
        diaFechamento: _fechamento,
        diaVencimento: _vencimento,
      );
      if (!mounted) return;
      avisar(context, widget.cartao == null ? 'Cartão criado' : 'Cartão atualizado');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _erro = mensagemDeErro(e);
          _salvando = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final brilho = Theme.of(context).brightness;
    final limite = lerValor(_limite.text);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: SizedBox(
            width: 280,
            child: CartaoCredito(
              nome: _nome.text.trim().isEmpty ? 'Meu cartão' : _nome.text.trim(),
              cor: _cor,
              rotuloDestaque: limite == null ? null : 'Limite',
              destaque: limite == null
                  ? null
                  : Text(moeda(limite), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
              rodape: 'fecha ${dia2(_fechamento)} · vence ${dia2(_vencimento)}',
            ),
          ),
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _nome,
          onChanged: (_) => setState(() {}),
          textCapitalization: TextCapitalization.words,
          maxLength: 30,
          decoration: const InputDecoration(labelText: 'Nome', hintText: 'Ex.: Nubank, Inter', counterText: ''),
        ),
        const SizedBox(height: 14),
        const Sobrescrito('Cor'),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final chave in chavesDeCor)
              Semantics(
                button: true,
                selected: chave == _cor,
                label: rotulosDeCor[chave] ?? chave,
                child: Pressionavel(
                  onTap: () => setState(() => _cor = chave),
                  escala: 0.85,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: corDaChave(chave, brilho),
                      border: Border.all(color: chave == _cor ? cores.texto : Colors.transparent, width: 2.5),
                    ),
                    child: chave == _cor ? const Icon(Icons.check_rounded, color: Colors.white, size: 20) : null,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 18),
        TextField(
          controller: _limite,
          onChanged: (_) => setState(() {}),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          autocorrect: false,
          enableSuggestions: false,
          decoration: const InputDecoration(labelText: 'Limite (opcional)', prefixText: 'R\$ '),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: _SeletorDia(
                rotulo: 'Fecha dia',
                dia: _fechamento,
                onMudar: (d) => setState(() => _fechamento = d),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _SeletorDia(
                rotulo: 'Vence dia',
                dia: _vencimento,
                onMudar: (d) => setState(() => _vencimento = d),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Compras até o fechamento entram na fatura que vence no dia escolhido.',
          style: TextStyle(fontSize: 12, color: cores.textoMudo),
        ),
        if (_erro != null) ...[
          const SizedBox(height: 12),
          Text(_erro!, style: TextStyle(color: cores.perigo, fontWeight: FontWeight.w500)),
        ],
        const SizedBox(height: 20),
        BotaoPrincipal(rotulo: 'Salvar', carregando: _salvando, onTap: _salvar),
      ],
    );
  }
}

class _SeletorDia extends StatelessWidget {
  const _SeletorDia({required this.rotulo, required this.dia, required this.onMudar});

  final String rotulo;
  final int dia;
  final ValueChanged<int> onMudar;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    Widget seta(IconData icone, int delta) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.selectionClick();
            onMudar(((dia - 1 + delta) % 31 + 31) % 31 + 1);
          },
          child: Padding(padding: const EdgeInsets.all(8), child: Icon(icone, size: 20, color: cores.textoMudo)),
        );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: cores.escuro ? Colors.white.withValues(alpha: 0.045) : cores.mudo.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cores.borda),
      ),
      child: Column(
        children: [
          Text(rotulo, style: TextStyle(fontSize: 12, color: cores.textoMudo)),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              seta(Icons.remove_rounded, -1),
              SizedBox(
                width: 44,
                child: Text(
                  dia2(dia),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.5),
                ),
              ),
              seta(Icons.add_rounded, 1),
            ],
          ),
        ],
      ),
    );
  }
}
