import 'dart:async';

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
import 'login_tela.dart' show BotaoPrincipal;

/// Novo lancamento (sem [transacao]) ou edicao. Fecha devolvendo a mensagem
/// pra mostrar na tela anterior; null = cancelou.
///
/// Mesmas regras do site: cartao e parcelas so na criacao e so pra despesa;
/// no cartao/parcelado a data nao se edita (ela e o vencimento da fatura).
class TransacaoFormTela extends StatefulWidget {
  const TransacaoFormTela({super.key, this.transacao, this.tipoInicial, this.noCartao = false});

  final Transacao? transacao;
  final Tipo? tipoInicial;

  /// Atalho "No cartao": ja abre com o primeiro cartao escolhido.
  final bool noCartao;

  @override
  State<TransacaoFormTela> createState() => _TransacaoFormTelaState();
}

class _TransacaoFormTelaState extends State<TransacaoFormTela> {
  static const _maximoParcelas = 48;
  static const _valorMaximo = 1000000.0;

  late final TextEditingController _valor;
  late final TextEditingController _descricao;

  late Tipo _tipo;
  String? _categoria;
  late DateTime _data;
  String? _cartaoId;
  int _parcelas = 1;
  bool _todasAsParcelas = false;
  String? _erroValor;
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
    _tipo = t?.tipo ?? widget.tipoInicial ?? Tipo.despesa;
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
        if (widget.noCartao && cartoes.isNotEmpty) _cartaoId = cartoes.first.id;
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
    if (tipo == _tipo) return;
    HapticFeedback.selectionClick();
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
    final valor = lerValor(_valor.text);
    String? erroValor;
    if (valor == null) {
      erroValor = 'Informe um valor maior que zero.';
    } else if (valor > _valorMaximo) {
      erroValor = 'Valor máximo: ${moeda(_valorMaximo)}.';
    }
    setState(() {
      _erroValor = erroValor;
      _faltaCategoria = _categoria == null;
    });
    if (erroValor != null || _categoria == null) {
      HapticFeedback.heavyImpact();
      return;
    }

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
          valor: valor!,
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
          valor: valor!,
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
      avisar(context, mensagemDeErro(e), tipo: TipoAviso.erro);
    }
  }

  Future<void> _excluir() async {
    final t = _original!;
    final cores = context.cores;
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
            style: FilledButton.styleFrom(backgroundColor: cores.perigo, foregroundColor: Colors.white),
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
      avisar(context, mensagemDeErro(e), tipo: TipoAviso.erro);
    }
  }

  @override
  Widget build(BuildContext context) {
    final titulo = _editando ? 'Editar' : (_tipo == Tipo.despesa ? 'Nova despesa' : 'Nova receita');
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: FundoAmbiente(
        intensidade: 0.55,
        child: Column(
          children: [
            CabecalhoTela(
              titulo: titulo,
              acoes: [
                if (_editando)
                  BotaoIcone(icone: Icons.delete_outline_rounded, dica: 'Excluir', onTap: _salvando ? null : _excluir),
              ],
            ),
            Expanded(
              child: _carregandoOpcoes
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
            ),
          ],
        ),
      ),
    );
  }

  Widget _formulario(BuildContext context) {
    final cores = context.cores;
    final original = _original;
    final despesa = _tipo == Tipo.despesa;
    final cartao = _cartaoEscolhido;
    final valorDigitado = lerValor(_valor.text);
    final mostraCartao = !_editando && despesa && _cartoes.isNotEmpty;
    final mostraParcelas = !_editando && despesa;
    final corTipo = despesa ? cores.despesa : cores.receita;
    final categorias = _categorias.where((c) => c.aceita(_tipo)).toList();

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(20, 4, 20, MediaQuery.of(context).padding.bottom + 24),
      children: [
        if (original != null && (original.autorNome != null || original.origem != 'manual'))
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              [
                if (original.autorNome != null) 'Lançado por ${primeiroNome(original.autorNome!)}',
                if (original.origem == 'whatsapp') 'via WhatsApp',
                if (original.origem == 'recorrente') 'lançamento recorrente',
              ].join(' · '),
              style: TextStyle(fontSize: 12.5, color: cores.textoMudo),
            ),
          ),
        _AlternarTipo(tipo: _tipo, habilitado: _podeMudarTipo, onMudar: _mudarTipo),
        const SizedBox(height: 24),
        // Valor grande no centro.
        Text(
          original?.parcelada ?? false
              ? 'Valor desta parcela'
              : _parcelas > 1
                  ? 'Valor total'
                  : 'Quanto?',
          textAlign: TextAlign.center,
          style: TextStyle(color: cores.textoMudo, fontSize: 13),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              r'R$',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: corTipo.withValues(alpha: 0.7)),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: IntrinsicWidth(
          child: TextField(
            controller: _valor,
            autofocus: !_editando,
            textAlign: TextAlign.left,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            autocorrect: false,
            enableSuggestions: false,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
            onChanged: (_) => setState(() => _erroValor = null),
            cursorColor: corTipo,
            style: TextStyle(
              fontSize: 48,
              fontWeight: FontWeight.w700,
              letterSpacing: -2,
              color: corTipo,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            decoration: InputDecoration(
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              hintText: '0,00',
              hintStyle: TextStyle(color: corTipo.withValues(alpha: 0.35)),
              contentPadding: EdgeInsets.zero,
              isDense: true,
            ),
          ),
              ),
            ),
          ],
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          child: _erroValor == null
              ? const SizedBox(width: double.infinity)
              : Text(_erroValor!, textAlign: TextAlign.center, style: TextStyle(color: cores.perigo, fontSize: 13)),
        ),
        const SizedBox(height: 18),
        TextField(
          controller: _descricao,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(
            hintText: 'Descrição (opcional) — ex.: mercado do mês',
            prefixIcon: Icon(Icons.notes_rounded),
          ),
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            const Expanded(child: Sobrescrito('Categoria')),
            if (_faltaCategoria) Text('Escolha uma', style: TextStyle(color: cores.perigo, fontSize: 12.5)),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in categorias)
              _ChipCategoria(
                categoria: c,
                selecionada: c.nome == _categoria,
                onTap: () => setState(() {
                  _categoria = c.nome;
                  _faltaCategoria = false;
                }),
              ),
          ],
        ),
        if (mostraCartao) ...[
          const SizedBox(height: 24),
          const Sobrescrito('Pagamento'),
          const SizedBox(height: 10),
          SizedBox(
            height: 64,
            child: ListView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              children: [
                _ChipPagamento(
                  nome: 'Sem cartão',
                  detalhe: 'Pix, débito, dinheiro',
                  cor: null,
                  selecionado: _cartaoId == null,
                  onTap: () => setState(() => _cartaoId = null),
                ),
                for (final c in _cartoes)
                  _ChipPagamento(
                    nome: c.nome,
                    detalhe: 'fecha ${dia2(c.diaFechamento)} · vence ${dia2(c.diaVencimento)}',
                    cor: c.cor,
                    selecionado: c.id == _cartaoId,
                    onTap: () => setState(() => _cartaoId = c.id),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 24),
        Sobrescrito(cartao != null || _parcelas > 1 || original?.dataCompra != null ? 'Data da compra' : 'Data'),
        const SizedBox(height: 10),
        _SeletorData(data: _data, habilitado: _dataEditavel, onMudar: (d) => setState(() => _data = d), onOutra: _escolherData),
        if (!_dataEditavel || cartao != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              !_dataEditavel
                  ? 'No cartão ou parcelado a data não muda. Para mudar, exclua e lance de novo.'
                  : 'Conta no mês de vencimento da fatura.',
              style: TextStyle(fontSize: 12, color: cores.textoMudo),
            ),
          ),
        if (mostraParcelas) ...[
          const SizedBox(height: 24),
          _SeletorParcelas(
            parcelas: _parcelas,
            maximo: _maximoParcelas,
            valorParcela: valorDigitado == null ? null : valorDigitado / _parcelas,
            onMudar: (n) => setState(() => _parcelas = n),
          ),
        ],
        if (original != null && original.parcelada) ...[
          const SizedBox(height: 14),
          Painel(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Aplicar a todas as parcelas', style: TextStyle(fontWeight: FontWeight.w600)),
                      Text('Descrição e categoria mudam na compra inteira; o valor só nesta parcela.',
                          style: TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
                Switch(value: _todasAsParcelas, onChanged: (v) => setState(() => _todasAsParcelas = v)),
              ],
            ),
          ),
        ],
        const SizedBox(height: 28),
        BotaoPrincipal(
          rotulo: _editando ? 'Salvar alterações' : (despesa ? 'Lançar despesa' : 'Lançar receita'),
          icone: Icons.check_rounded,
          carregando: _salvando,
          onTap: _salvar,
        ),
      ],
    );
  }
}

/// Despesa | Receita com a pilula deslizando (vermelha/verde).
class _AlternarTipo extends StatelessWidget {
  const _AlternarTipo({required this.tipo, required this.habilitado, required this.onMudar});

  final Tipo tipo;
  final bool habilitado;
  final ValueChanged<Tipo> onMudar;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final despesa = tipo == Tipo.despesa;
    final cor = despesa ? cores.despesa : cores.receita;

    Widget opcao(Tipo t, IconData icone, String rotulo) {
      final ativo = t == tipo;
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: habilitado ? () => onMudar(t) : null,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icone, size: 18, color: ativo ? Colors.white : cores.textoMudo),
              const SizedBox(width: 6),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 200),
                style: TextStyle(
                  fontFamily: fonteApp,
                  fontWeight: FontWeight.w600,
                  fontSize: 14.5,
                  color: ativo ? Colors.white : cores.textoMudo,
                ),
                child: Text(rotulo),
              ),
            ],
          ),
        ),
      );
    }

    return Opacity(
      opacity: habilitado ? 1 : 0.6,
      child: Container(
        height: 50,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: cores.card.withValues(alpha: cores.escuro ? 0.6 : 0.9),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: cores.borda),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedAlign(
              duration: const Duration(milliseconds: 380),
              curve: curvaSuave,
              alignment: despesa ? Alignment.centerLeft : Alignment.centerRight,
              child: FractionallySizedBox(
                widthFactor: 0.5,
                heightFactor: 1,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    color: cor,
                    boxShadow: [BoxShadow(color: cor.withValues(alpha: 0.45), blurRadius: 18, spreadRadius: -6, offset: const Offset(0, 6))],
                  ),
                ),
              ),
            ),
            Row(
              children: [
                opcao(Tipo.despesa, Icons.north_east_rounded, 'Despesa'),
                opcao(Tipo.receita, Icons.south_west_rounded, 'Receita'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ChipCategoria extends StatelessWidget {
  const _ChipCategoria({required this.categoria, required this.selecionada, required this.onTap});

  final Categoria categoria;
  final bool selecionada;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final cor = corDaChave(categoria.cor, Theme.of(context).brightness);
    return Pressionavel(
      onTap: onTap,
      escala: 0.92,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: curvaSuave,
        padding: const EdgeInsets.fromLTRB(8, 7, 14, 7),
        decoration: BoxDecoration(
          color: selecionada ? cor.withValues(alpha: 0.2) : cores.card.withValues(alpha: cores.escuro ? 0.55 : 0.9),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: selecionada ? cor : cores.borda, width: selecionada ? 1.5 : 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(color: cor.withValues(alpha: selecionada ? 1 : 0.18), shape: BoxShape.circle),
              child: Icon(iconeDaChave(categoria.icone), size: 15, color: selecionada ? Colors.white : cor),
            ),
            const SizedBox(width: 7),
            Text(
              categoria.nome,
              style: TextStyle(fontWeight: selecionada ? FontWeight.w700 : FontWeight.w500, fontSize: 13.5),
            ),
          ],
        ),
      ),
    );
  }
}

/// Mini-cartao (com o degrade da cor) ou "Sem cartao".
class _ChipPagamento extends StatelessWidget {
  const _ChipPagamento({
    required this.nome,
    required this.detalhe,
    required this.cor,
    required this.selecionado,
    required this.onTap,
  });

  final String nome;
  final String detalhe;
  final String? cor;
  final bool selecionado;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final base = cor == null ? null : corDaChave(cor, Brightness.light);
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: Pressionavel(
        onTap: onTap,
        escala: 0.94,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          width: 150,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: base == null
                ? null
                : LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [base, Color.lerp(base, Colors.black, 0.45)!],
                  ),
            color: base == null ? cores.card.withValues(alpha: cores.escuro ? 0.6 : 0.9) : null,
            border: Border.all(
              color: selecionado ? cores.texto : (base == null ? cores.borda : Colors.white.withValues(alpha: 0.15)),
              width: selecionado ? 2 : 1,
            ),
            boxShadow: selecionado && base != null
                ? [BoxShadow(color: base.withValues(alpha: 0.5), blurRadius: 16, spreadRadius: -6, offset: const Offset(0, 6))]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      nome,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontWeight: FontWeight.w700, color: base == null ? cores.texto : Colors.white),
                    ),
                  ),
                  if (selecionado)
                    Icon(Icons.check_circle_rounded, size: 16, color: base == null ? cores.primaria : Colors.white),
                ],
              ),
              Text(
                detalhe,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  color: base == null ? cores.textoMudo : Colors.white.withValues(alpha: 0.8),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Hoje | Ontem | outra data.
class _SeletorData extends StatelessWidget {
  const _SeletorData({required this.data, required this.habilitado, required this.onMudar, required this.onOutra});

  final DateTime data;
  final bool habilitado;
  final ValueChanged<DateTime> onMudar;
  final VoidCallback onOutra;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final agora = DateTime.now();
    final hoje = DateTime(agora.year, agora.month, agora.day);
    final ontem = hoje.subtract(const Duration(days: 1));
    final outra = data != hoje && data != ontem;

    Widget chip(String rotulo, bool ativo, VoidCallback onTap, {IconData? icone}) => Expanded(
          child: Pressionavel(
            onTap: habilitado ? onTap : null,
            escala: 0.95,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: ativo ? cores.primaria.withValues(alpha: 0.18) : cores.card.withValues(alpha: cores.escuro ? 0.55 : 0.9),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: ativo ? cores.primaria : cores.borda, width: ativo ? 1.5 : 1),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icone != null) ...[Icon(icone, size: 16, color: ativo ? cores.primaria : cores.textoMudo), const SizedBox(width: 6)],
                  Text(
                    rotulo,
                    style: TextStyle(
                      fontWeight: ativo ? FontWeight.w700 : FontWeight.w500,
                      color: habilitado ? cores.texto : cores.textoMudo,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );

    return Row(
      children: [
        chip('Hoje', data == hoje, () => onMudar(hoje)),
        const SizedBox(width: 8),
        chip('Ontem', data == ontem, () => onMudar(ontem)),
        const SizedBox(width: 8),
        chip(outra ? dataCurta(data) : 'Outra', outra, onOutra, icone: Icons.event_rounded),
      ],
    );
  }
}

class _SeletorParcelas extends StatefulWidget {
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
  State<_SeletorParcelas> createState() => _SeletorParcelasState();
}

class _SeletorParcelasState extends State<_SeletorParcelas> {
  Timer? _repetir;

  void _passo(int delta) {
    final novo = (widget.parcelas + delta).clamp(1, widget.maximo);
    if (novo != widget.parcelas) {
      HapticFeedback.selectionClick();
      widget.onMudar(novo);
    }
  }

  /// Segurar o botao acelera (como no site com a seta do teclado).
  void _segurar(int delta) {
    _repetir?.cancel();
    _repetir = Timer.periodic(const Duration(milliseconds: 90), (_) => _passo(delta));
  }

  void _soltar() => _repetir?.cancel();

  @override
  void dispose() {
    _repetir?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final p = widget.parcelas;

    Widget botao(IconData icone, int delta, bool ativo) => GestureDetector(
          onTap: ativo ? () => _passo(delta) : null,
          onLongPressStart: ativo ? (_) => _segurar(delta) : null,
          onLongPressEnd: (_) => _soltar(),
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: ativo ? cores.primaria.withValues(alpha: 0.16) : cores.mudo.withValues(alpha: 0.5),
            ),
            child: Icon(icone, color: ativo ? cores.primaria : cores.textoMudo),
          ),
        );

    return Painel(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Parcelas', style: TextStyle(fontWeight: FontWeight.w600)),
                Text(
                  p == 1
                      ? 'À vista'
                      : widget.valorParcela == null
                          ? '${p}x'
                          : '${p}x de ${moeda(widget.valorParcela!)}',
                  style: TextStyle(fontSize: 12.5, color: cores.textoMudo),
                ),
              ],
            ),
          ),
          botao(Icons.remove_rounded, -1, p > 1),
          SizedBox(
            width: 54,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 150),
              transitionBuilder: (f, a) => ScaleTransition(scale: a, child: f),
              child: Text(
                '${p}x',
                key: ValueKey(p),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          botao(Icons.add_rounded, 1, p < widget.maximo),
        ],
      ),
    );
  }
}
