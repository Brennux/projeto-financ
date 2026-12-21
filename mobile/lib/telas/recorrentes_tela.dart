import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../auth/auth_controller.dart';
import '../ui/categoria_visual.dart';
import '../ui/formatos.dart';
import '../ui/tema.dart';
import '../widgets/comuns.dart';
import '../widgets/visual.dart';
import 'login_tela.dart';

/// Lancamentos recorrentes (espelha settings/recurring + RecorrenciasManager do
/// site): aluguel, salario, assinaturas -- cadastra uma vez e o app lanca
/// sozinho todo mes.
class RecorrentesTela extends StatefulWidget {
  const RecorrentesTela({super.key});

  @override
  State<RecorrentesTela> createState() => _RecorrentesTelaState();
}

const _fallback = 'Outros';
const _valorMaximo = 1000000.0;

class _RecorrentesTelaState extends State<RecorrentesTela> {
  List<Recorrente>? _itens;
  List<Categoria> _categorias = const [];
  String? _erro;

  /// Ids com o switch esperando a resposta do servidor.
  final Set<String> _alternando = {};
  int _pedido = 0;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  /// [manterOrdem]: depois de pausar/retomar, nao reordena (o item nao "pula").
  Future<void> _carregar({bool manterOrdem = false}) async {
    final pedido = ++_pedido;
    final api = AppScope.api(context);
    try {
      final categorias = await api.categorias();
      final itens = await api.recorrentes();
      if (!mounted || pedido != _pedido) return;
      setState(() {
        _categorias = categorias;
        _itens = _ordenar(itens, manterOrdem ? _itens : null);
        _erro = null;
      });
    } catch (e) {
      if (!mounted || pedido != _pedido || e is NaoAutenticadoException) return;
      final mensagem = mensagemDeErro(e);
      setState(() => _erro = mensagem);
      if (_itens != null) avisar(context, mensagem, tipo: TipoAviso.erro);
    }
  }

  /// Ativos primeiro, depois pelo dia e pela descricao (como o site).
  List<Recorrente> _ordenar(List<Recorrente> itens, List<Recorrente>? anterior) {
    if (anterior != null) {
      final posicao = {for (var i = 0; i < anterior.length; i++) anterior[i].id: i};
      return itens..sort((a, b) => (posicao[a.id] ?? 1 << 30).compareTo(posicao[b.id] ?? 1 << 30));
    }
    return itens
      ..sort((a, b) {
        if (a.ativo != b.ativo) return a.ativo ? -1 : 1;
        final dia = a.diaDoMes.compareTo(b.diaDoMes);
        return dia != 0 ? dia : a.descricao.toLowerCase().compareTo(b.descricao.toLowerCase());
      });
  }

  Categoria? _categoria(String nome) {
    for (final c in _categorias) {
      if (c.nome == nome) return c;
    }
    return null;
  }

  void _trocarAtivo(String id, bool ativo) {
    _itens = [
      for (final r in _itens ?? const <Recorrente>[]) r.id == id ? _comAtivo(r, ativo) : r,
    ];
  }

  /// Pausa/retoma na hora; desfaz se o servidor recusar.
  Future<void> _alternar(Recorrente r, bool ativo) async {
    if (_alternando.contains(r.id)) return;
    final api = AppScope.api(context);
    setState(() {
      _alternando.add(r.id);
      _trocarAtivo(r.id, ativo);
    });
    try {
      await api.ativarRecorrente(r.id, ativo);
      if (!mounted) return;
      setState(() => _alternando.remove(r.id));
      avisar(
        context,
        ativo ? 'Lançamento retomado.' : 'Lançamento pausado.',
        icone: ativo ? Icons.play_arrow_rounded : Icons.pause_rounded,
      );
      // A proxima data pode mudar ao retomar.
      _carregar(manterOrdem: true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _alternando.remove(r.id);
        _trocarAtivo(r.id, !ativo);
      });
      avisar(context, mensagemDeErro(e), tipo: TipoAviso.erro);
    }
  }

  Future<void> _abrirFormulario([Recorrente? recorrente]) async {
    final resultado = await abrirFolha<String>(
      context,
      titulo: recorrente == null ? 'Novo recorrente' : 'Editar recorrente',
      corpo: (_) => _FormRecorrente(
        recorrente: recorrente,
        categorias: _categorias,
        onExcluir: recorrente == null ? null : () => _excluir(recorrente),
      ),
    );
    if (resultado == null || !mounted) return;
    if (resultado.isNotEmpty) avisar(context, resultado);
    _carregar();
  }

  Future<bool> _excluir(Recorrente r) async {
    final ok = await confirmar(
      context,
      titulo: 'Excluir "${r.descricao}"?',
      mensagem: 'Ele para de ser lançado nos próximos meses. Os lançamentos que já foram feitos continuam no extrato.',
    );
    if (!ok || !mounted) return false;
    final api = AppScope.api(context);
    try {
      await api.excluirRecorrente(r.id);
      if (mounted) avisar(context, 'Lançamento recorrente excluído.', icone: Icons.delete_rounded);
      return true;
    } catch (e) {
      if (mounted) avisar(context, mensagemDeErro(e), tipo: TipoAviso.erro);
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final itens = _itens;
    return TelaInterna(
      titulo: 'Recorrentes',
      onRecarregar: _carregar,
      botaoFlutuante: itens == null
          ? null
          : BotaoPrincipal(rotulo: 'Novo recorrente', icone: Icons.add_rounded, onTap: () => _abrirFormulario()),
      filhos: [
        if (itens == null && _erro != null)
          MensagemErro(mensagem: _erro!, onTentarDeNovo: _carregar)
        else if (itens == null) ...[
          const Esqueleto(altura: 190, raio: 24),
          const SizedBox(height: Espaco.secao),
          const Esqueleto(altura: 18, largura: 160),
          const SizedBox(height: 12),
          const Esqueleto(altura: 320, raio: 24),
        ] else ...[
          Entrada(child: _Resumo(itens: itens)),
          const SizedBox(height: Espaco.secao),
          if (itens.isEmpty)
            Entrada(
              indice: 1,
              child: Painel(
                child: EstadoVazio(
                  icone: Icons.event_repeat_rounded,
                  mensagem: 'Nenhum lançamento recorrente ainda',
                  detalhe: 'Cadastre aluguel, salário e assinaturas: o app lança sozinho todo mês.',
                  acao: OutlinedButton.icon(
                    onPressed: () => _abrirFormulario(),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Cadastrar o primeiro'),
                  ),
                ),
              ),
            )
          else ...[
            Entrada(indice: 1, child: TituloSecao('${itens.length} ${itens.length == 1 ? 'lançamento' : 'lançamentos'}')),
            Entrada(
              indice: 1,
              child: Painel(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  children: [
                    for (var i = 0; i < itens.length; i++) ...[
                      if (i > 0) Divider(indent: 72, endIndent: 16, color: context.cores.borda.withValues(alpha: 0.6)),
                      _linhaComExclusao(itens[i]),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ],
    );
  }

  Widget _linhaComExclusao(Recorrente r) {
    return Dismissible(
      key: ValueKey('recorrente-${r.id}'),
      direction: DismissDirection.endToStart,
      background: const _FundoExcluir(),
      confirmDismiss: (_) => _excluir(r),
      onDismissed: (_) {
        setState(() => _itens = _itens?.where((x) => x.id != r.id).toList());
        _carregar(manterOrdem: true);
      },
      child: _LinhaRecorrente(
        recorrente: r,
        categoria: _categoria(r.categoria),
        ocupado: _alternando.contains(r.id),
        onTap: () => _abrirFormulario(r),
        onAlternar: (v) => _alternar(r, v),
      ),
    );
  }
}

Recorrente _comAtivo(Recorrente r, bool ativo) => Recorrente(
      id: r.id,
      tipo: r.tipo,
      valor: r.valor,
      categoria: r.categoria,
      descricao: r.descricao,
      diaDoMes: r.diaDoMes,
      proximaData: r.proximaData,
      ativo: ativo,
      autor: r.autor,
    );

/// "hoje", "amanhã", "em 5 dias"; null se longe.
String? _quando(DateTime data) {
  final agora = DateTime.now();
  final hoje = DateTime(agora.year, agora.month, agora.day);
  final dias = DateTime(data.year, data.month, data.day).difference(hoje).inDays;
  if (dias < 0) return null;
  if (dias == 0) return 'hoje';
  if (dias == 1) return 'amanhã';
  if (dias <= 31) return 'em $dias dias';
  return null;
}

// ------------------------------------------------------------------ resumo

class _Resumo extends StatelessWidget {
  const _Resumo({required this.itens});

  final List<Recorrente> itens;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final ativos = itens.where((r) => r.ativo).toList();
    final receitas = ativos.where((r) => r.tipo == Tipo.receita).fold<double>(0, (s, r) => s + r.valor);
    final despesas = ativos.where((r) => r.tipo == Tipo.despesa).fold<double>(0, (s, r) => s + r.valor);
    final saldo = receitas - despesas;
    final pausados = itens.length - ativos.length;
    final soma = receitas + despesas;

    return Painel(
      gradiente: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [cores.primaria.withValues(alpha: 0.2), cores.primaria2.withValues(alpha: 0.07)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(child: Sobrescrito('Todo mês, no automático')),
              Text(
                pausados == 0 ? '${ativos.length} ativos' : '${ativos.length} ativos · $pausados pausados',
                style: TextStyle(fontSize: 12, color: cores.textoMudo),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _Bloco(rotulo: 'Entradas fixas', valor: receitas, cor: cores.receita, icone: Icons.south_west_rounded),
              ),
              Container(width: 1, height: 52, margin: const EdgeInsets.symmetric(horizontal: 14), color: cores.borda),
              Expanded(
                child: _Bloco(rotulo: 'Saídas fixas', valor: despesas, cor: cores.despesa, icone: Icons.north_east_rounded),
              ),
            ],
          ),
          if (soma > 0) ...[
            const SizedBox(height: 18),
            // Proporcao entradas x saidas, crescendo ao abrir.
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 1100),
              curve: curvaSuave,
              builder: (context, t, _) => ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: SizedBox(
                  height: 8,
                  child: Row(
                    children: [
                      if (receitas > 0)
                        Expanded(
                          flex: (receitas / soma * 1000 * t).round().clamp(1, 1000),
                          child: ColoredBox(color: cores.receita),
                        ),
                      if (receitas > 0 && despesas > 0) const SizedBox(width: 3),
                      if (despesas > 0)
                        Expanded(
                          flex: (despesas / soma * 1000 * t).round().clamp(1, 1000),
                          child: ColoredBox(color: cores.despesa),
                        ),
                      if (t < 0.999)
                        Expanded(
                          flex: ((1 - t) * 1000).round().clamp(1, 1000),
                          child: ColoredBox(color: cores.mudo.withValues(alpha: 0.6)),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(
                  saldo >= 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                  size: 18,
                  color: saldo >= 0 ? cores.receita : cores.despesa,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    saldo >= 0 ? 'Sobra fixa por mês' : 'Falta fixa por mês',
                    style: TextStyle(fontSize: 13, color: cores.textoMudo),
                  ),
                ),
                Text(
                  valorVisivel(context, saldo.abs()),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: saldo >= 0 ? cores.receita : cores.despesa,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Bloco extends StatelessWidget {
  const _Bloco({required this.rotulo, required this.valor, required this.cor, required this.icone});

  final String rotulo;
  final double valor;
  final Color cor;
  final IconData icone;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(color: cor.withValues(alpha: 0.15), shape: BoxShape.circle),
              child: Icon(icone, size: 13, color: cor),
            ),
            const SizedBox(width: 6),
            Flexible(child: Text(rotulo, style: TextStyle(fontSize: 12.5, color: cores.textoMudo))),
          ],
        ),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: ValorMonetario(
            valor: valor,
            cor: cor,
            estilo: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.8),
          ),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------- linha

class _LinhaRecorrente extends StatelessWidget {
  const _LinhaRecorrente({
    required this.recorrente,
    required this.categoria,
    required this.ocupado,
    required this.onTap,
    required this.onAlternar,
  });

  final Recorrente recorrente;
  final Categoria? categoria;
  final bool ocupado;
  final VoidCallback onTap;
  final ValueChanged<bool> onAlternar;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final r = recorrente;
    final cor = corDaChave(categoria?.cor, Theme.of(context).brightness);
    final receita = r.tipo == Tipo.receita;
    final quando = _quando(r.proximaData);
    final detalhes = [
      r.categoria,
      'todo dia ${r.diaDoMes}',
      if (r.autor != null && r.autor!.trim().isNotEmpty && r.autor != AppScope.lerAuth(context).usuario?.nome) primeiroNome(r.autor!),
    ].join(' · ');

    return Pressionavel(
      onTap: onTap,
      escala: 0.98,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
        child: Row(
          children: [
            AnimatedOpacity(
              duration: const Duration(milliseconds: 250),
              opacity: r.ativo ? 1 : 0.45,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  IconeCategoria(icone: iconeDaChave(categoria?.icone), cor: cor),
                  // Dia do mes num selinho, como um calendario.
                  Positioned(
                    right: -5,
                    bottom: -5,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 20),
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      decoration: BoxDecoration(
                        color: cores.card,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: cores.borda),
                      ),
                      child: Text(
                        '${r.diaDoMes}',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: cores.texto),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 250),
                opacity: r.ativo ? 1 : 0.6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            r.descricao,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15, letterSpacing: -0.2),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${receita ? '+' : '−'} ${valorVisivel(context, r.valor)}',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5,
                            color: receita ? cores.receita : cores.texto,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detalhes,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5, color: cores.textoMudo),
                    ),
                    const SizedBox(height: 5),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: r.ativo
                          ? Row(
                              key: const ValueKey('ativo'),
                              children: [
                                Icon(Icons.event_available_rounded, size: 13, color: cores.primaria),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    'Próximo em ${dataCurtaSemAno(r.proximaData)}${quando == null ? '' : ' · $quando'}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: cores.primaria),
                                  ),
                                ),
                              ],
                            )
                          : Row(
                              key: const ValueKey('pausado'),
                              children: [
                                Icon(Icons.pause_circle_rounded, size: 13, color: cores.textoMudo),
                                const SizedBox(width: 4),
                                Text(
                                  'Pausado',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: cores.textoMudo),
                                ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 4),
            Semantics(
              label: r.ativo ? 'Pausar ${r.descricao}' : 'Retomar ${r.descricao}',
              child: Switch(
                value: r.ativo,
                onChanged: ocupado
                    ? null
                    : (v) {
                        HapticFeedback.selectionClick();
                        onAlternar(v);
                      },
              ),
            ),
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

class _FormRecorrente extends StatefulWidget {
  const _FormRecorrente({required this.categorias, this.recorrente, this.onExcluir});

  final List<Categoria> categorias;
  final Recorrente? recorrente;
  final Future<bool> Function()? onExcluir;

  @override
  State<_FormRecorrente> createState() => _FormRecorrenteState();
}

class _FormRecorrenteState extends State<_FormRecorrente> {
  late Tipo _tipo = widget.recorrente?.tipo ?? Tipo.despesa;
  late final TextEditingController _valor =
      TextEditingController(text: widget.recorrente == null ? '' : valorParaCampo(widget.recorrente!.valor));
  late final TextEditingController _descricao = TextEditingController(text: widget.recorrente?.descricao ?? '');
  late String? _categoria = widget.recorrente?.categoria ?? _padrao(_tipo);
  late int? _dia = widget.recorrente?.diaDoMes;

  bool _tentou = false;
  bool _salvando = false;
  String? _erro;

  bool get _editando => widget.recorrente != null;

  @override
  void dispose() {
    _valor.dispose();
    _descricao.dispose();
    super.dispose();
  }

  List<Categoria> get _opcoes => widget.categorias.where((c) => c.aceita(_tipo)).toList();

  /// "Outros" se aceitar o tipo; senao a primeira que aceitar.
  String? _padrao(Tipo tipo) {
    final opcoes = widget.categorias.where((c) => c.aceita(tipo)).toList();
    if (opcoes.any((c) => c.nome == _fallback)) return _fallback;
    return opcoes.isEmpty ? null : opcoes.first.nome;
  }

  void _mudarTipo(Tipo tipo) {
    if (tipo == _tipo) return;
    HapticFeedback.selectionClick();
    setState(() {
      _tipo = tipo;
      if (!_opcoes.any((c) => c.nome == _categoria)) _categoria = _padrao(tipo);
    });
  }

  String? get _erroValor {
    if (!_tentou) return null;
    final v = lerValor(_valor.text);
    if (v == null) return 'Informe um valor maior que zero.';
    if (v > _valorMaximo) return 'Valor máximo: ${moeda(_valorMaximo)}.';
    return null;
  }

  String? get _erroDescricao =>
      _tentou && _descricao.text.trim().isEmpty ? 'Descreva o lançamento (ex.: Aluguel).' : null;

  Future<void> _salvar() async {
    setState(() {
      _tentou = true;
      _erro = null;
    });
    final valor = lerValor(_valor.text);
    final descricao = _descricao.text.trim();
    final categoria = _categoria;
    final dia = _dia;
    if (_erroValor != null || _erroDescricao != null) {
      HapticFeedback.heavyImpact();
      return;
    }
    if (categoria == null || !_opcoes.any((c) => c.nome == categoria)) {
      HapticFeedback.heavyImpact();
      setState(() => _erro = 'Escolha uma categoria.');
      return;
    }
    if (dia == null) {
      HapticFeedback.heavyImpact();
      setState(() => _erro = 'Escolha o dia do mês.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _salvando = true);
    final api = AppScope.api(context);
    try {
      await api.salvarRecorrente(
        widget.recorrente?.id,
        tipo: _tipo,
        valor: valor!,
        categoria: categoria,
        descricao: descricao,
        diaDoMes: dia,
      );
      if (!mounted) return;
      Navigator.of(context).pop(_editando ? 'Lançamento recorrente atualizado.' : 'Lançamento recorrente criado.');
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

  String _ajudaDia(int dia) {
    final partes = <String>['Lançado todo dia $dia.'];
    if (dia > 28) partes.add('Em meses mais curtos, vai no último dia do mês.');
    if (!_editando && dia < DateTime.now().day) partes.add('Como esse dia já passou neste mês, começa no mês que vem.');
    return partes.join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final brilho = Theme.of(context).brightness;
    final corTipo = _tipo == Tipo.receita ? cores.receita : cores.despesa;
    final opcoes = _opcoes;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Lançado automaticamente todo mês no dia escolhido.',
          style: TextStyle(fontSize: 13, color: cores.textoMudo),
        ),
        const SizedBox(height: 16),
        _SeletorTipo(tipo: _tipo, onMudar: _salvando ? null : _mudarTipo),
        const SizedBox(height: 18),
        TextField(
          controller: _valor,
          enabled: !_salvando,
          autofocus: !_editando,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          autocorrect: false,
          enableSuggestions: false,
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
          textInputAction: TextInputAction.next,
          onChanged: (_) => setState(() {}),
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w700,
            letterSpacing: -1,
            color: corTipo,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
          decoration: InputDecoration(
            labelText: 'Valor',
            hintText: '0,00',
            prefixText: r'R$ ',
            prefixStyle: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: corTipo.withValues(alpha: 0.7)),
            errorText: _erroValor,
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _descricao,
          enabled: !_salvando,
          maxLength: 80,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: 'Descrição',
            hintText: 'Ex.: Aluguel, Salário, Netflix',
            errorText: _erroDescricao,
          ),
        ),
        const SizedBox(height: 10),
        const Sobrescrito('Categoria'),
        const SizedBox(height: 10),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          switchInCurve: curvaSuave,
          transitionBuilder: (f, a) => FadeTransition(opacity: a, child: SizeTransition(sizeFactor: a, child: f)),
          child: opcoes.isEmpty
              ? Text(
                  'Nenhuma categoria aceita ${_tipo == Tipo.receita ? 'receita' : 'despesa'}.',
                  key: ValueKey('vazio-$_tipo'),
                  style: TextStyle(color: cores.textoMudo),
                )
              : Wrap(
                  key: ValueKey(_tipo),
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in opcoes)
                      _ChipCategoria(
                        nome: c.nome,
                        icone: iconeDaChave(c.icone),
                        cor: corDaChave(c.cor, brilho),
                        ativa: c.nome == _categoria,
                        onTap: _salvando
                            ? null
                            : () => setState(() {
                                  _categoria = c.nome;
                                  _erro = null;
                                }),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            const Expanded(child: Sobrescrito('Todo dia')),
            if (_dia != null)
              Text('dia $_dia', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: cores.primaria)),
          ],
        ),
        const SizedBox(height: 10),
        _GradeDias(
          selecionado: _dia,
          onMudar: _salvando
              ? null
              : (d) => setState(() {
                    _dia = d;
                    _erro = null;
                  }),
        ),
        const SizedBox(height: 10),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: curvaSuave,
          alignment: Alignment.topCenter,
          child: Text(
            _dia == null ? 'Escolha o dia do mês em que ele é lançado.' : _ajudaDia(_dia!),
            style: TextStyle(fontSize: 12.5, color: cores.textoMudo, height: 1.35),
          ),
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
          rotulo: _editando ? 'Salvar alterações' : 'Criar recorrente',
          icone: _editando ? Icons.check_rounded : Icons.add_rounded,
          carregando: _salvando,
          onTap: _salvar,
        ),
        if (widget.onExcluir != null) ...[
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: _salvando ? null : _excluir,
            style: TextButton.styleFrom(foregroundColor: cores.perigo, minimumSize: const Size.fromHeight(48)),
            icon: const Icon(Icons.delete_outline_rounded),
            label: const Text('Excluir recorrente'),
          ),
        ],
      ],
    );
  }
}

/// Despesa | Receita com o fundo deslizando para o lado escolhido.
class _SeletorTipo extends StatelessWidget {
  const _SeletorTipo({required this.tipo, required this.onMudar});

  final Tipo tipo;
  final ValueChanged<Tipo>? onMudar;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final cor = tipo == Tipo.receita ? cores.receita : cores.despesa;
    return Container(
      height: 50,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: cores.mudo.withValues(alpha: cores.escuro ? 0.7 : 0.8),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: cores.borda),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: const Duration(milliseconds: 320),
            curve: curvaSuave,
            alignment: tipo == Tipo.despesa ? Alignment.centerLeft : Alignment.centerRight,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              heightFactor: 1,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 320),
                decoration: BoxDecoration(
                  color: cor.withValues(alpha: cores.escuro ? 0.22 : 0.16),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: cor.withValues(alpha: 0.5)),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final t in Tipo.values)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: t == tipo,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onMudar == null ? null : () => onMudar!(t),
                      child: Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              t == Tipo.receita ? Icons.south_west_rounded : Icons.north_east_rounded,
                              size: 17,
                              color: t == tipo ? (t == Tipo.receita ? cores.receita : cores.despesa) : cores.textoMudo,
                            ),
                            const SizedBox(width: 6),
                            AnimatedDefaultTextStyle(
                              duration: const Duration(milliseconds: 220),
                              style: TextStyle(
                                fontFamily: fonteApp,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: t == tipo ? cores.texto : cores.textoMudo,
                              ),
                              child: Text(t == Tipo.receita ? 'Receita' : 'Despesa'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ChipCategoria extends StatelessWidget {
  const _ChipCategoria({required this.nome, required this.icone, required this.cor, required this.ativa, required this.onTap});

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
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: ativa ? FontWeight.w600 : FontWeight.w500,
                  color: ativa ? cores.texto : cores.texto.withValues(alpha: 0.85),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Calendario de 1 a 31 para escolher o dia do mes.
class _GradeDias extends StatelessWidget {
  const _GradeDias({required this.selecionado, required this.onMudar});

  final int? selecionado;
  final ValueChanged<int>? onMudar;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final hoje = DateTime.now().day;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: cores.mudo.withValues(alpha: cores.escuro ? 0.45 : 0.55),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cores.borda),
      ),
      child: GridView.count(
        crossAxisCount: 7,
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 4,
        crossAxisSpacing: 4,
        children: [
          for (var d = 1; d <= 31; d++)
            Semantics(
              button: true,
              selected: d == selecionado,
              label: 'Dia $d',
              child: Pressionavel(
                escala: 0.82,
                onTap: onMudar == null ? null : () => onMudar!(d),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 240),
                  curve: curvaSuave,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: d == selecionado ? cores.degrade : null,
                    boxShadow: d == selecionado ? cores.brilho(0.7) : null,
                    border: d == hoje && d != selecionado
                        ? Border.all(color: cores.primaria.withValues(alpha: 0.6), width: 1.5)
                        : null,
                  ),
                  child: Text(
                    '$d',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: d == selecionado ? FontWeight.w700 : FontWeight.w500,
                      color: d == selecionado ? cores.textoPrimaria : (d > 28 ? cores.textoMudo : cores.texto),
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
