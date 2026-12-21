import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../auth/auth_controller.dart';
import '../ui/categoria_visual.dart';
import '../ui/tema.dart';
import '../widgets/comuns.dart';
import '../widgets/visual.dart';
import 'login_tela.dart';

/// Categorias do household (espelha settings/categories + CategoriasManager do
/// site): cor, icone, tipos e as palavras-chave que o bot do WhatsApp usa.
class CategoriasTela extends StatefulWidget {
  const CategoriasTela({super.key});

  @override
  State<CategoriasTela> createState() => _CategoriasTelaState();
}

enum _Filtro { todas, despesa, receita }

/// Nome da categoria que recebe os lancamentos de uma categoria excluida
/// (CATEGORIA_FALLBACK do site).
const _fallback = 'Outros';

class _CategoriasTelaState extends State<CategoriasTela> {
  List<Categoria>? _categorias;
  String? _erro;
  _Filtro _filtro = _Filtro.todas;
  int _pedido = 0;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  /// Sempre busca de novo: o `uso` muda a cada lancamento.
  Future<void> _carregar() async {
    final pedido = ++_pedido;
    final api = AppScope.api(context);
    try {
      final lista = await api.categorias(recarregar: true);
      if (!mounted || pedido != _pedido) return;
      setState(() {
        _categorias = lista;
        _erro = null;
      });
    } catch (e) {
      if (!mounted || pedido != _pedido || e is NaoAutenticadoException) return;
      final mensagem = mensagemDeErro(e);
      setState(() => _erro = mensagem);
      if (_categorias != null) avisar(context, mensagem, tipo: TipoAviso.erro);
    }
  }

  List<Categoria> _filtradas(List<Categoria> todas) => switch (_filtro) {
        _Filtro.todas => todas,
        _Filtro.despesa => todas.where((c) => c.aceita(Tipo.despesa)).toList(),
        _Filtro.receita => todas.where((c) => c.aceita(Tipo.receita)).toList(),
      };

  Future<void> _abrirFormulario([Categoria? categoria]) async {
    final resultado = await abrirFolha<String>(
      context,
      titulo: categoria == null ? 'Nova categoria' : 'Editar categoria',
      corpo: (_) => _FormCategoria(
        categoria: categoria,
        onExcluir: categoria == null || categoria.sistema ? null : () => _excluir(categoria),
      ),
    );
    if (resultado == null || !mounted) return;
    if (resultado.isNotEmpty) avisar(context, resultado);
    _carregar();
  }

  /// Confirma e exclui. Devolve true se excluiu (a lista e recarregada por quem chamou).
  Future<bool> _excluir(Categoria c) async {
    final ok = await confirmar(context, titulo: 'Excluir ${c.nome}?', mensagem: _mensagemExclusao(c));
    if (!ok || !mounted) return false;
    final api = AppScope.api(context);
    try {
      await api.excluirCategoria(c.id);
      if (mounted) avisar(context, 'Categoria ${c.nome} excluída.', icone: Icons.delete_rounded);
      return true;
    } catch (e) {
      if (mounted) avisar(context, mensagemDeErro(e), tipo: TipoAviso.erro);
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final categorias = _categorias;
    return TelaInterna(
      titulo: 'Categorias',
      onRecarregar: _carregar,
      botaoFlutuante: categorias == null
          ? null
          : BotaoPrincipal(rotulo: 'Nova categoria', icone: Icons.add_rounded, onTap: () => _abrirFormulario()),
      filhos: [
        if (categorias == null && _erro != null)
          MensagemErro(mensagem: _erro!, onTentarDeNovo: _carregar)
        else if (categorias == null) ...[
          const Esqueleto(altura: 44, raio: 999),
          const SizedBox(height: 14),
          const Esqueleto(altura: 420, raio: 24),
        ] else ...[
          Entrada(
            indice: 1,
            child: _Pilulas<_Filtro>(
              valor: _filtro,
              onMudar: (f) => setState(() => _filtro = f),
              opcoes: [
                (_Filtro.todas, 'Todas', categorias.length),
                (_Filtro.despesa, 'Despesas', categorias.where((c) => c.aceita(Tipo.despesa)).length),
                (_Filtro.receita, 'Receitas', categorias.where((c) => c.aceita(Tipo.receita)).length),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Entrada(
            indice: 2,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              switchInCurve: curvaSuave,
              transitionBuilder: (filho, a) => FadeTransition(
                opacity: a,
                child: SlideTransition(
                  position: Tween(begin: const Offset(0, 0.02), end: Offset.zero).animate(a),
                  child: filho,
                ),
              ),
              child: KeyedSubtree(key: ValueKey(_filtro), child: _lista(_filtradas(categorias))),
            ),
          ),
        ],
      ],
    );
  }

  Widget _lista(List<Categoria> lista) {
    final cores = context.cores;
    if (lista.isEmpty) {
      return const Painel(
        child: EstadoVazioCompacto(icone: Icons.sell_outlined, mensagem: 'Nenhuma categoria deste tipo.'),
      );
    }
    return Painel(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        children: [
          for (var i = 0; i < lista.length; i++) ...[
            if (i > 0) Divider(indent: 72, endIndent: 16, color: cores.borda.withValues(alpha: 0.6)),
            _linhaComExclusao(lista[i]),
          ],
        ],
      ),
    );
  }

  Widget _linhaComExclusao(Categoria c) {
    final linha = _LinhaCategoria(categoria: c, onTap: () => _abrirFormulario(c));
    if (c.sistema) return linha;
    return Dismissible(
      key: ValueKey('categoria-${c.id}'),
      direction: DismissDirection.endToStart,
      background: const _FundoExcluir(),
      confirmDismiss: (_) => _excluir(c),
      onDismissed: (_) {
        setState(() => _categorias = _categorias?.where((x) => x.id != c.id).toList());
        _carregar();
      },
      child: linha,
    );
  }
}


String _mensagemExclusao(Categoria c) {
  final lancamentos = c.uso == 0
      ? 'Ela não tem lançamentos. '
      : c.uso == 1
          ? 'O lançamento dela passa para "$_fallback". '
          : 'Os ${c.uso} lançamentos dela passam para "$_fallback". ';
  return '${lancamentos}O orçamento dessa categoria, se houver, é removido.';
}

// ------------------------------------------------------------------ resumo

class _LinhaCategoria extends StatelessWidget {
  const _LinhaCategoria({required this.categoria, required this.onTap});

  final Categoria categoria;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final c = categoria;
    final cor = corDaChave(c.cor, Theme.of(context).brightness);
    final detalhe = c.palavrasChave.isNotEmpty
        ? c.palavrasChave.join(', ')
        : c.sistema
            ? 'Usada quando nenhuma outra combina com a mensagem'
            : 'Sem palavras-chave: o bot reconhece só pelo nome';

    return Pressionavel(
      onTap: onTap,
      escala: 0.98,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            IconeCategoria(icone: iconeDaChave(c.icone), cor: cor),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          c.nome,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15, letterSpacing: -0.2),
                        ),
                      ),
                      if (c.sistema) ...[
                        const SizedBox(width: 5),
                        Icon(Icons.lock_rounded, size: 13, color: cores.textoMudo),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    detalhe,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: cores.textoMudo,
                      fontStyle: c.palavrasChave.isEmpty ? FontStyle.italic : FontStyle.normal,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${c.uso}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                Text(c.uso == 1 ? 'lançamento' : 'lançamentos', style: TextStyle(fontSize: 11, color: cores.textoMudo)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Mini selo "Despesa"/"Receita" ao lado do nome.
class _PontoTipo extends StatelessWidget {
  const _PontoTipo({required this.tipo});

  final Tipo tipo;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final cor = tipo == Tipo.receita ? cores.receita : cores.despesa;
    return Container(
      margin: const EdgeInsets.only(right: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: cor.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(999)),
      child: Text(
        tipo == Tipo.receita ? 'Receita' : 'Despesa',
        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: cor),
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

/// Seletor em pilulas com contagem (filtros da lista).
class _Pilulas<T> extends StatelessWidget {
  const _Pilulas({required this.valor, required this.opcoes, required this.onMudar});

  final T valor;
  final List<(T, String, int)> opcoes;
  final ValueChanged<T> onMudar;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: cores.card.withValues(alpha: cores.escuro ? 0.55 : 0.9),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: cores.borda),
      ),
      child: Row(
        children: [
          for (final (v, rotulo, n) in opcoes)
            Expanded(
              child: Pressionavel(
                escala: 0.94,
                onTap: v == valor ? null : () => onMudar(v),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 280),
                  curve: curvaSuave,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    gradient: v == valor ? cores.degrade : null,
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: v == valor ? cores.brilho(0.6) : null,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          rotulo,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: v == valor ? cores.textoPrimaria : cores.textoMudo,
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '$n',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: (v == valor ? cores.textoPrimaria : cores.textoMudo).withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// -------------------------------------------------------------- formulario

class _FormCategoria extends StatefulWidget {
  const _FormCategoria({this.categoria, this.onExcluir});

  final Categoria? categoria;

  /// null = nao pode excluir (nova ou do sistema).
  final Future<bool> Function()? onExcluir;

  @override
  State<_FormCategoria> createState() => _FormCategoriaState();
}

class _FormCategoriaState extends State<_FormCategoria> {
  static const _maxPalavras = 50;
  static const _maxLetrasPalavra = 40;

  late final TextEditingController _nome = TextEditingController(text: widget.categoria?.nome ?? '');
  final _palavra = TextEditingController();
  final _focoPalavra = FocusNode();

  late final Set<Tipo> _tipos = widget.categoria == null ? {Tipo.despesa} : widget.categoria!.tipos.toSet();
  late String _cor = chavesDeCor.contains(widget.categoria?.cor) ? widget.categoria!.cor : 'azul';
  late String _icone = chavesDeIcone.contains(widget.categoria?.icone) ? widget.categoria!.icone : 'outros';
  late final List<String> _palavras = [...?widget.categoria?.palavrasChave];

  bool _salvando = false;
  String? _erro;

  bool get _sistema => widget.categoria?.sistema ?? false;
  bool get _editando => widget.categoria != null;

  @override
  void dispose() {
    _nome.dispose();
    _palavra.dispose();
    _focoPalavra.dispose();
    super.dispose();
  }

  void _alternarTipo(Tipo tipo) {
    if (_tipos.contains(tipo) && _tipos.length == 1) {
      HapticFeedback.heavyImpact();
      setState(() => _erro = 'Escolha despesa, receita ou as duas.');
      return;
    }
    setState(() {
      _erro = null;
      _tipos.contains(tipo) ? _tipos.remove(tipo) : _tipos.add(tipo);
    });
  }

  /// Acrescenta o que foi digitado (aceita varias separadas por virgula).
  void _adicionarPalavras(String texto) {
    final novas = texto.split(RegExp(r'[,;\n]')).map((p) => p.trim()).where((p) => p.isNotEmpty);
    String? problema;
    final existentes = _palavras.map((p) => p.toLowerCase()).toSet();
    final aceitas = <String>[];
    for (final p in novas) {
      if (p.length > _maxLetrasPalavra) {
        problema = 'Cada palavra-chave pode ter até $_maxLetrasPalavra letras.';
      } else if (_palavras.length + aceitas.length >= _maxPalavras) {
        problema = 'Use no máximo $_maxPalavras palavras-chave.';
      } else if (existentes.add(p.toLowerCase())) {
        aceitas.add(p);
      }
    }
    if (aceitas.isNotEmpty) HapticFeedback.selectionClick();
    setState(() {
      _palavras.addAll(aceitas);
      _erro = problema;
    });
  }

  void _digitouPalavra(String texto) {
    // Virgula fecha a palavra na hora, como um chip.
    final corte = texto.lastIndexOf(RegExp(r'[,;]'));
    if (corte < 0) return;
    _adicionarPalavras(texto.substring(0, corte));
    final resto = texto.substring(corte + 1).trimLeft();
    _palavra.value = TextEditingValue(text: resto, selection: TextSelection.collapsed(offset: resto.length));
  }

  void _enviarPalavra() {
    _adicionarPalavras(_palavra.text);
    _palavra.clear();
    _focoPalavra.requestFocus();
  }

  Future<void> _salvar() async {
    if (_palavra.text.trim().isNotEmpty) {
      _adicionarPalavras(_palavra.text);
      _palavra.clear();
    }
    final nome = _nome.text.trim();
    if (nome.isEmpty) {
      setState(() => _erro = 'Dê um nome para a categoria.');
      return;
    }
    if (_tipos.isEmpty) {
      setState(() => _erro = 'Escolha despesa, receita ou as duas.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _salvando = true;
      _erro = null;
    });
    final api = AppScope.api(context);
    try {
      await api.salvarCategoria(
        widget.categoria?.id,
        nome: nome,
        tipos: [for (final t in Tipo.values) if (_tipos.contains(t)) t],
        cor: _cor,
        icone: _icone,
        palavrasChave: List.of(_palavras),
      );
      if (!mounted) return;
      Navigator.of(context).pop(_editando ? 'Categoria atualizada.' : 'Categoria criada.');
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
    // Vazio = recarrega sem outro aviso (quem excluiu ja avisou).
    if (excluiu && mounted) Navigator.of(context).pop('');
  }

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final brilho = Theme.of(context).brightness;
    final cor = corDaChave(_cor, brilho);
    final nomeDigitado = _nome.text.trim();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Previa ao vivo.
        Center(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 320),
            switchInCurve: Curves.easeOutBack,
            transitionBuilder: (filho, a) => ScaleTransition(scale: a, child: FadeTransition(opacity: a, child: filho)),
            child: Container(
              key: ValueKey('$_cor/$_icone'),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                boxShadow: [BoxShadow(color: cor.withValues(alpha: 0.35), blurRadius: 28, spreadRadius: -6, offset: const Offset(0, 10))],
              ),
              child: IconeCategoria(icone: iconeDaChave(_icone), cor: cor, tamanho: 72),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          nomeDigitado.isEmpty ? 'Sua categoria' : nomeDigitado,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
            color: nomeDigitado.isEmpty ? cores.textoMudo : cores.texto,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [for (final t in Tipo.values) if (_tipos.contains(t)) _PontoTipo(tipo: t)],
        ),
        const SizedBox(height: 20),
        if (_sistema) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: cores.primaria.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Icon(Icons.lock_rounded, size: 18, color: cores.primaria),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Categoria do sistema: recebe o que nenhuma outra reconhece. O nome e os tipos não mudam, '
                    'mas você pode trocar cor, ícone e palavras-chave.',
                    style: TextStyle(fontSize: 12.5, color: cores.texto, height: 1.35),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        TextField(
          controller: _nome,
          enabled: !_sistema && !_salvando,
          maxLength: 30,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.next,
          onChanged: (_) => setState(() => _erro = null),
          decoration: const InputDecoration(labelText: 'Nome', hintText: 'Ex.: Farmácia', counterText: ''),
        ),
        const SizedBox(height: 18),
        const Sobrescrito('Usada para'),
        const SizedBox(height: 10),
        Row(
          children: [
            for (final t in Tipo.values) ...[
              if (t != Tipo.values.first) const SizedBox(width: 10),
              Expanded(
                child: _ChipTipo(
                  tipo: t,
                  ativo: _tipos.contains(t),
                  onTap: _sistema || _salvando ? null : () => _alternarTipo(t),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            const Sobrescrito('Cor'),
            const SizedBox(width: 8),
            Text(rotulosDeCor[_cor] ?? '', style: TextStyle(fontSize: 12, color: cor, fontWeight: FontWeight.w600)),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final chave in chavesDeCor)
              _BolinhaCor(
                cor: corDaChave(chave, brilho),
                rotulo: rotulosDeCor[chave] ?? chave,
                ativa: chave == _cor,
                onTap: () => setState(() => _cor = chave),
              ),
          ],
        ),
        const SizedBox(height: 20),
        const Sobrescrito('Ícone'),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 6,
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          children: [
            for (final chave in chavesDeIcone)
              _OpcaoIcone(
                icone: iconeDaChave(chave),
                rotulo: chave,
                cor: cor,
                ativa: chave == _icone,
                onTap: () => setState(() => _icone = chave),
              ),
          ],
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            const Expanded(child: Sobrescrito('Palavras-chave')),
            Text('${_palavras.length}/$_maxPalavras', style: TextStyle(fontSize: 11.5, color: cores.textoMudo)),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Se a mensagem do WhatsApp tiver uma dessas palavras (ou o nome da categoria), o lançamento cai aqui. '
          'Acentos e maiúsculas não importam.',
          style: TextStyle(fontSize: 12.5, color: cores.textoMudo, height: 1.35),
        ),
        const SizedBox(height: 12),
        AnimatedSize(
          duration: const Duration(milliseconds: 260),
          curve: curvaSuave,
          alignment: Alignment.topCenter,
          child: _palavras.isEmpty
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final p in _palavras)
                        _ChipPalavra(
                          key: ValueKey(p),
                          texto: p,
                          cor: cor,
                          onRemover: _salvando
                              ? null
                              : () {
                                  HapticFeedback.selectionClick();
                                  setState(() => _palavras.remove(p));
                                },
                        ),
                    ],
                  ),
                ),
        ),
        TextField(
          controller: _palavra,
          focusNode: _focoPalavra,
          enabled: !_salvando,
          textInputAction: TextInputAction.done,
          onChanged: _digitouPalavra,
          onSubmitted: (_) => _enviarPalavra(),
          decoration: InputDecoration(
            hintText: 'Adicionar (ex.: farmácia, drogaria)',
            prefixIcon: const Icon(Icons.sell_outlined, size: 20),
            suffixIcon: ListenableBuilder(
              listenable: _palavra,
              builder: (context, _) => AnimatedOpacity(
                duration: const Duration(milliseconds: 180),
                opacity: _palavra.text.trim().isEmpty ? 0.35 : 1,
                child: IconButton(
                  tooltip: 'Adicionar palavra-chave',
                  onPressed: _palavra.text.trim().isEmpty ? null : _enviarPalavra,
                  icon: Icon(Icons.add_circle_rounded, color: cores.primaria),
                ),
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          child: _erro == null
              ? const SizedBox(height: 22)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(4, 12, 4, 10),
                  child: Row(
                    children: [
                      Icon(Icons.error_rounded, size: 16, color: cores.perigo),
                      const SizedBox(width: 8),
                      Expanded(child: Text(_erro!, style: TextStyle(color: cores.perigo, fontSize: 13))),
                    ],
                  ),
                ),
        ),
        ListenableBuilder(
          listenable: _nome,
          builder: (context, _) => BotaoPrincipal(
            rotulo: _editando ? 'Salvar alterações' : 'Criar categoria',
            icone: _editando ? Icons.check_rounded : Icons.add_rounded,
            carregando: _salvando,
            onTap: _nome.text.trim().isEmpty || _tipos.isEmpty ? null : _salvar,
          ),
        ),
        if (widget.onExcluir != null) ...[
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: _salvando ? null : _excluir,
            style: TextButton.styleFrom(foregroundColor: cores.perigo, minimumSize: const Size.fromHeight(48)),
            icon: const Icon(Icons.delete_outline_rounded),
            label: const Text('Excluir categoria'),
          ),
        ],
      ],
    );
  }
}

class _ChipTipo extends StatelessWidget {
  const _ChipTipo({required this.tipo, required this.ativo, required this.onTap});

  final Tipo tipo;
  final bool ativo;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final cor = tipo == Tipo.receita ? cores.receita : cores.despesa;
    return Semantics(
      checked: ativo,
      button: true,
      child: Pressionavel(
        onTap: onTap,
        escala: 0.95,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: onTap == null ? 0.55 : 1,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            curve: curvaSuave,
            padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 12),
            decoration: BoxDecoration(
              color: ativo ? cor.withValues(alpha: 0.14) : Colors.transparent,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: ativo ? cor.withValues(alpha: 0.7) : cores.borda, width: ativo ? 1.5 : 1),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  transitionBuilder: (f, a) => ScaleTransition(scale: a, child: f),
                  child: Icon(
                    ativo ? Icons.check_circle_rounded : (tipo == Tipo.receita ? Icons.south_west_rounded : Icons.north_east_rounded),
                    key: ValueKey(ativo),
                    size: 18,
                    color: ativo ? cor : cores.textoMudo,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  tipo == Tipo.receita ? 'Receita' : 'Despesa',
                  style: TextStyle(fontWeight: FontWeight.w600, color: ativo ? cores.texto : cores.textoMudo),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BolinhaCor extends StatelessWidget {
  const _BolinhaCor({required this.cor, required this.rotulo, required this.ativa, required this.onTap});

  final Color cor;
  final String rotulo;
  final bool ativa;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Semantics(
      label: rotulo,
      selected: ativa,
      button: true,
      child: Pressionavel(
        onTap: onTap,
        escala: 0.85,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          curve: curvaSuave,
          width: 42,
          height: 42,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: ativa ? cores.texto.withValues(alpha: 0.85) : Colors.transparent, width: 2),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color.lerp(cor, Colors.white, 0.15)!, cor],
              ),
              boxShadow: ativa ? [BoxShadow(color: cor.withValues(alpha: 0.5), blurRadius: 12, spreadRadius: -2)] : null,
            ),
            child: AnimatedScale(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutBack,
              scale: ativa ? 1 : 0,
              child: const Icon(Icons.check_rounded, size: 18, color: Colors.white),
            ),
          ),
        ),
      ),
    );
  }
}

class _OpcaoIcone extends StatelessWidget {
  const _OpcaoIcone({required this.icone, required this.rotulo, required this.cor, required this.ativa, required this.onTap});

  final IconData icone;
  final String rotulo;
  final Color cor;
  final bool ativa;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Semantics(
      label: rotulo,
      selected: ativa,
      button: true,
      child: Pressionavel(
        onTap: onTap,
        escala: 0.85,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: curvaSuave,
          decoration: BoxDecoration(
            color: ativa ? cor.withValues(alpha: 0.18) : cores.mudo.withValues(alpha: cores.escuro ? 0.6 : 0.5),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: ativa ? cor.withValues(alpha: 0.8) : Colors.transparent, width: 1.5),
          ),
          child: AnimatedScale(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutBack,
            scale: ativa ? 1.12 : 1,
            child: Icon(icone, size: 21, color: ativa ? cor : cores.textoMudo),
          ),
        ),
      ),
    );
  }
}

class _ChipPalavra extends StatelessWidget {
  const _ChipPalavra({super.key, required this.texto, required this.cor, required this.onRemover});

  final String texto;
  final Color cor;
  final VoidCallback? onRemover;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.6, end: 1),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutBack,
      builder: (context, s, filho) => Transform.scale(scale: s, child: filho),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
        decoration: BoxDecoration(
          color: cor.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: cor.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                texto,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: cores.texto),
              ),
            ),
            const SizedBox(width: 2),
            Semantics(
              button: true,
              label: 'Remover $texto',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onRemover,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(Icons.close_rounded, size: 15, color: cores.textoMudo),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
