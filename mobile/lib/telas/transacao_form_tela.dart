import 'package:material_ui/material_ui.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../auth/auth_controller.dart';
import '../ui/categoria_visual.dart';
import '../ui/formatos.dart';
import '../widgets/comuns.dart';

/// Novo lancamento (sem [transacao]) ou edicao. Fecha devolvendo a mensagem
/// pra mostrar na tela anterior; null = cancelou.
///
/// Mesmas regras do site: cartao e parcelas so na criacao e so pra despesa;
/// no cartao/parcelado a data nao se edita (ela e o vencimento da fatura).
class TransacaoFormTela extends StatefulWidget {
  const TransacaoFormTela({super.key, this.transacao});

  final Transacao? transacao;

  @override
  State<TransacaoFormTela> createState() => _TransacaoFormTelaState();
}

class _TransacaoFormTelaState extends State<TransacaoFormTela> {
  static const _maximoParcelas = 48;
  static const _valorMaximo = 1000000.0;

  final _form = GlobalKey<FormState>();
  late final TextEditingController _valor;
  late final TextEditingController _descricao;

  late Tipo _tipo;
  String? _categoria;
  late DateTime _data;
  String? _cartaoId;
  int _parcelas = 1;
  bool _todasAsParcelas = false;
  bool _faltaCategoria = false;

  List<Categoria> _categorias = [];
  List<Cartao> _cartoes = [];
  bool _carregandoOpcoes = true;
  String? _erroOpcoes;
  bool _salvando = false;

  Transacao? get _original => widget.transacao;
  bool get _editando => _original != null;
  bool get _podeMudarTipo => !(_original?.parcelada ?? false);
  bool get _dataEditavel => _original?.dataEditavel ?? true;

  @override
  void initState() {
    super.initState();
    final t = _original;
    _valor = TextEditingController(text: t == null ? '' : valorParaCampo(t.valor));
    _descricao = TextEditingController(text: t?.descricao ?? '');
    _tipo = t?.tipo ?? Tipo.despesa;
    _categoria = t?.categoria;
    final hoje = DateTime.now();
    _data = t?.dataCompra ?? t?.data ?? DateTime(hoje.year, hoje.month, hoje.day);
    _carregarOpcoes();
  }

  @override
  void dispose() {
    _valor.dispose();
    _descricao.dispose();
    super.dispose();
  }

  Future<void> _carregarOpcoes() async {
    final api = AppScope.api(context);
    try {
      final categorias = await api.categorias();
      // Cartao so se escolhe na criacao.
      final cartoes = _editando ? <Cartao>[] : await api.cartoes();
      if (!mounted) return;
      setState(() {
        _categorias = categorias;
        _cartoes = cartoes;
        _carregandoOpcoes = false;
        _erroOpcoes = null;
      });
    } catch (e) {
      if (!mounted || e is NaoAutenticadoException) return;
      setState(() {
        _erroOpcoes = mensagemDeErro(e);
        _carregandoOpcoes = false;
      });
    }
  }

  Categoria? get _categoriaEscolhida {
    for (final c in _categorias) {
      if (c.nome == _categoria) return c;
    }
    return null;
  }

  Cartao? get _cartaoEscolhido {
    for (final c in _cartoes) {
      if (c.id == _cartaoId) return c;
    }
    return null;
  }

  void _mudarTipo(Tipo tipo) {
    setState(() {
      _tipo = tipo;
      if (tipo == Tipo.receita) {
        _cartaoId = null;
        _parcelas = 1;
      }
      // Categoria que nao aceita o novo tipo sai da selecao.
      final categoria = _categoriaEscolhida;
      if (categoria != null && !categoria.aceita(tipo)) _categoria = null;
    });
  }

  Future<void> _escolherCategoria() async {
    final opcoes = _categorias.where((c) => c.aceita(_tipo)).toList();
    final brilho = Theme.of(context).brightness;
    final escolhida = await _escolherNaLista<String>(
      titulo: 'Categoria',
      itens: [
        for (final c in opcoes)
          _OpcaoLista(
            valor: c.nome,
            titulo: c.nome,
            icone: iconeDaChave(c.icone),
            cor: corDaChave(c.cor, brilho),
            selecionada: c.nome == _categoria,
          ),
      ],
    );
    if (escolhida != null) {
      setState(() {
        _categoria = escolhida;
        _faltaCategoria = false;
      });
    }
  }

  Future<void> _escolherCartao() async {
    final brilho = Theme.of(context).brightness;
    final escolhido = await _escolherNaLista<String>(
      titulo: 'Forma de pagamento',
      itens: [
        _OpcaoLista(
          valor: '',
          titulo: 'Sem cartão',
          subtitulo: 'Dinheiro, Pix, débito',
          icone: Icons.payments_outlined,
          cor: Theme.of(context).colorScheme.primary,
          selecionada: _cartaoId == null,
        ),
        for (final c in _cartoes)
          _OpcaoLista(
            valor: c.id,
            titulo: c.nome,
            subtitulo: 'Fecha dia ${c.diaFechamento} · vence dia ${c.diaVencimento}',
            icone: Icons.credit_card,
            cor: corDaChave(c.cor, brilho),
            selecionada: c.id == _cartaoId,
          ),
      ],
    );
    if (escolhido != null) setState(() => _cartaoId = escolhido.isEmpty ? null : escolhido);
  }

  Future<T?> _escolherNaLista<T>({required String titulo, required List<_OpcaoLista<T>> itens}) {
    return showModalBottomSheet<T>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (contexto) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(contexto).height * 0.75),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Text(titulo, style: Theme.of(contexto).textTheme.titleLarge),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final item in itens)
                      ListTile(
                        leading: CircleAvatar(
                          backgroundColor: item.cor.withValues(alpha: 0.15),
                          foregroundColor: item.cor,
                          child: Icon(item.icone, size: 20),
                        ),
                        title: Text(item.titulo),
                        subtitle: item.subtitulo == null ? null : Text(item.subtitulo!),
                        trailing: item.selecionada ? const Icon(Icons.check) : null,
                        onTap: () => Navigator.of(contexto).pop(item.valor),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _escolherData() async {
    final escolhida = await showDatePicker(
      context: context,
      initialDate: _data,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (escolhida != null) setState(() => _data = escolhida);
  }

  Future<void> _salvar() async {
    final valido = _form.currentState!.validate();
    setState(() => _faltaCategoria = _categoria == null);
    if (!valido || _categoria == null) return;

    final valor = lerValor(_valor.text)!;
    final descricao = _descricao.text.trim().isEmpty ? null : _descricao.text.trim();
    final api = AppScope.api(context);

    setState(() => _salvando = true);
    try {
      final String mensagem;
      final original = _original;
      if (original != null) {
        await api.editarTransacao(
          original.id,
          tipo: _tipo,
          valor: valor,
          categoria: _categoria!,
          descricao: descricao,
          data: _dataEditavel ? _data : null,
          todasAsParcelas: original.parcelada && _todasAsParcelas,
        );
        mensagem = 'Lançamento atualizado';
      } else {
        final despesa = _tipo == Tipo.despesa;
        final criadas = await api.criarTransacao(
          tipo: _tipo,
          valor: valor,
          categoria: _categoria!,
          descricao: descricao,
          data: _data,
          cartaoId: despesa ? _cartaoId : null,
          parcelas: despesa ? _parcelas : 1,
        );
        mensagem = criadas > 1 ? 'Lançamento salvo em ${criadas}x' : 'Lançamento salvo';
      }
      if (mounted) Navigator.of(context).pop(mensagem);
    } catch (e) {
      if (!mounted || e is NaoAutenticadoException) return;
      setState(() => _salvando = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(mensagemDeErro(e))));
    }
  }

  Future<void> _excluir() async {
    final t = _original!;
    final cores = Theme.of(context).colorScheme;
    final escolha = await showDialog<String>(
      context: context,
      builder: (contexto) => AlertDialog(
        title: const Text('Excluir lançamento?'),
        content: Text(
          t.parcelada
              ? 'Esta é a parcela ${t.parcelaNumero}/${t.parcelaTotal}. Dá pra excluir só ela ou a compra inteira.'
              : 'Essa ação não pode ser desfeita.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(contexto).pop(), child: const Text('Cancelar')),
          if (t.parcelada)
            TextButton(onPressed: () => Navigator.of(contexto).pop('uma'), child: const Text('Só esta parcela')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: cores.error, foregroundColor: cores.onError),
            onPressed: () => Navigator.of(contexto).pop(t.parcelada ? 'todas' : 'uma'),
            child: Text(t.parcelada ? 'Todas as parcelas' : 'Excluir'),
          ),
        ],
      ),
    );
    if (escolha == null || !mounted) return;

    final api = AppScope.api(context);
    setState(() => _salvando = true);
    try {
      await api.excluirTransacao(t.id, todasAsParcelas: escolha == 'todas');
      if (mounted) Navigator.of(context).pop(escolha == 'todas' ? 'Compra parcelada excluída' : 'Lançamento excluído');
    } catch (e) {
      if (!mounted || e is NaoAutenticadoException) return;
      setState(() => _salvando = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(mensagemDeErro(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_editando ? 'Editar lançamento' : 'Novo lançamento'),
        actions: [
          if (_editando)
            IconButton(
              tooltip: 'Excluir',
              icon: const Icon(Icons.delete_outline),
              onPressed: _salvando ? null : _excluir,
            ),
        ],
      ),
      body: _carregandoOpcoes
          ? const Center(child: CircularProgressIndicator())
          : _erroOpcoes != null
              ? MensagemErro(
                  mensagem: _erroOpcoes!,
                  onTentarDeNovo: () {
                    setState(() => _carregandoOpcoes = true);
                    _carregarOpcoes();
                  },
                )
              : _formulario(context),
    );
  }

  Widget _formulario(BuildContext context) {
    final tema = Theme.of(context);
    final original = _original;
    final despesa = _tipo == Tipo.despesa;
    final categoria = _categoriaEscolhida;
    final cartao = _cartaoEscolhido;
    final valorDigitado = lerValor(_valor.text);
    final mostraCartao = !_editando && despesa && _cartoes.isNotEmpty;
    final mostraParcelas = !_editando && despesa;

    return Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          if (original != null && (original.autorNome != null || original.origem == 'whatsapp'))
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(
                [
                  if (original.autorNome != null) 'Lançado por ${primeiroNome(original.autorNome!)}',
                  if (original.origem == 'whatsapp') 'via WhatsApp',
                  if (original.origem == 'recorrente') 'lançamento recorrente',
                ].join(' · '),
                style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
            ),
          SegmentedButton<Tipo>(
            segments: const [
              ButtonSegment(value: Tipo.despesa, label: Text('Despesa'), icon: Icon(Icons.north_east)),
              ButtonSegment(value: Tipo.receita, label: Text('Receita'), icon: Icon(Icons.south_west)),
            ],
            selected: {_tipo},
            onSelectionChanged: _podeMudarTipo ? (s) => _mudarTipo(s.first) : null,
          ),
          const SizedBox(height: 20),
          TextFormField(
            controller: _valor,
            autofocus: !_editando,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.next,
            style: tema.textTheme.headlineSmall,
            decoration: InputDecoration(
              labelText: original?.parcelada ?? false
                  ? 'Valor desta parcela'
                  : _parcelas > 1
                      ? 'Valor total'
                      : 'Valor',
              prefixText: r'R$ ',
            ),
            onChanged: (_) => setState(() {}),
            validator: (texto) {
              final valor = lerValor(texto ?? '');
              if (valor == null) return 'Informe um valor maior que zero.';
              if (valor > _valorMaximo) return 'Valor máximo: ${moeda(_valorMaximo)}.';
              return null;
            },
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _descricao,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(labelText: 'Descrição (opcional)', hintText: 'Ex.: mercado do mês'),
          ),
          const SizedBox(height: 16),
          _CampoEscolha(
            rotulo: 'Categoria',
            valor: _categoria,
            icone: categoria == null ? Icons.category_outlined : iconeDaChave(categoria.icone),
            corIcone: categoria == null ? null : corDaChave(categoria.cor, tema.brightness),
            erro: _faltaCategoria ? 'Escolha uma categoria.' : null,
            onTap: _escolherCategoria,
          ),
          if (mostraCartao) ...[
            const SizedBox(height: 16),
            _CampoEscolha(
              rotulo: 'Pagamento',
              valor: cartao?.nome ?? 'Sem cartão',
              icone: cartao == null ? Icons.payments_outlined : Icons.credit_card,
              corIcone: cartao == null ? null : corDaChave(cartao.cor, tema.brightness),
              onTap: _escolherCartao,
            ),
          ],
          const SizedBox(height: 16),
          _CampoEscolha(
            rotulo: cartao != null || _parcelas > 1 || original?.dataCompra != null ? 'Data da compra' : 'Data',
            valor: dataCurta(_data),
            icone: Icons.event_outlined,
            ajuda: !_dataEditavel
                ? 'No cartão ou parcelado a data não muda. Para mudar, exclua e lance de novo.'
                : cartao != null
                    ? 'Conta no mês de vencimento da fatura.'
                    : null,
            onTap: _dataEditavel ? _escolherData : null,
          ),
          if (mostraParcelas) ...[
            const SizedBox(height: 16),
            _SeletorParcelas(
              parcelas: _parcelas,
              maximo: _maximoParcelas,
              valorParcela: valorDigitado == null ? null : valorDigitado / _parcelas,
              onMudar: (n) => setState(() => _parcelas = n),
            ),
          ],
          if (original != null && original.parcelada) ...[
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _todasAsParcelas,
              onChanged: (v) => setState(() => _todasAsParcelas = v),
              title: const Text('Aplicar a todas as parcelas'),
              subtitle: const Text('Descrição e categoria mudam na compra inteira; o valor só nesta parcela.'),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _salvando ? null : _salvar,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            child: _salvando
                ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                : Text(_editando ? 'Salvar alterações' : 'Lançar'),
          ),
        ],
      ),
    );
  }
}

class _OpcaoLista<T> {
  const _OpcaoLista({
    required this.valor,
    required this.titulo,
    required this.icone,
    required this.cor,
    required this.selecionada,
    this.subtitulo,
  });

  final T valor;
  final String titulo;
  final String? subtitulo;
  final IconData icone;
  final Color cor;
  final bool selecionada;
}

/// Campo que abre um seletor ao tocar (categoria, cartao, data), com a cara
/// dos outros campos do formulario.
class _CampoEscolha extends StatelessWidget {
  const _CampoEscolha({
    required this.rotulo,
    required this.valor,
    required this.icone,
    required this.onTap,
    this.corIcone,
    this.erro,
    this.ajuda,
  });

  final String rotulo;
  final String? valor;
  final IconData icone;
  final Color? corIcone;
  final String? erro;
  final String? ajuda;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final habilitado = onTap != null;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: InputDecorator(
        isEmpty: valor == null,
        decoration: InputDecoration(
          labelText: rotulo,
          enabled: habilitado,
          errorText: erro,
          helperText: ajuda,
          helperMaxLines: 3,
          prefixIcon: Icon(icone, color: habilitado ? corIcone : null),
          suffixIcon: habilitado ? const Icon(Icons.expand_more) : null,
        ),
        child: Text(valor ?? ''),
      ),
    );
  }
}

class _SeletorParcelas extends StatelessWidget {
  const _SeletorParcelas({
    required this.parcelas,
    required this.maximo,
    required this.valorParcela,
    required this.onMudar,
  });

  final int parcelas;
  final int maximo;
  final double? valorParcela;
  final ValueChanged<int> onMudar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Parcelas', style: tema.textTheme.titleSmall),
              Text(
                parcelas == 1
                    ? 'À vista'
                    : valorParcela == null
                        ? '${parcelas}x'
                        : '${parcelas}x de ${moeda(valorParcela!)}',
                style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        IconButton.outlined(
          tooltip: 'Menos parcelas',
          onPressed: parcelas > 1 ? () => onMudar(parcelas - 1) : null,
          icon: const Icon(Icons.remove),
        ),
        SizedBox(
          width: 48,
          child: Text('${parcelas}x', textAlign: TextAlign.center, style: tema.textTheme.titleMedium),
        ),
        IconButton.outlined(
          tooltip: 'Mais parcelas',
          onPressed: parcelas < maximo ? () => onMudar(parcelas + 1) : null,
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }
}
