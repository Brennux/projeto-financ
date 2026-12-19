import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../auth/auth_controller.dart';
import '../ui/formatos.dart';
import '../ui/tema.dart';
import '../widgets/comuns.dart';

/// Extrato do mes, agrupado por dia, com busca.
class TransacoesTela extends StatefulWidget {
  const TransacoesTela({super.key, required this.mes, required this.versao, required this.onAbrirTransacao});

  final DateTime mes;
  final int versao;
  final ValueChanged<Transacao> onAbrirTransacao;

  @override
  State<TransacoesTela> createState() => _TransacoesTelaState();
}

class _TransacoesTelaState extends State<TransacoesTela> {
  final _campoBusca = TextEditingController();
  Timer? _esperaDigitacao;
  String _busca = '';

  List<Transacao>? _itens;
  Map<String, Categoria> _categorias = {};
  String? _erro;
  bool _carregando = true;
  int _pedido = 0;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void didUpdateWidget(TransacoesTela anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.mes != widget.mes) {
      _carregando = true;
      _erro = null;
      _carregar();
    } else if (anterior.versao != widget.versao) {
      _carregar();
    }
  }

  @override
  void dispose() {
    _esperaDigitacao?.cancel();
    _campoBusca.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    final pedido = ++_pedido;
    final api = AppScope.api(context);
    try {
      final categorias = await api.categorias();
      final itens = await api.transacoes(widget.mes, busca: _busca);
      if (!mounted || pedido != _pedido) return;
      setState(() {
        _categorias = {for (final c in categorias) c.nome: c};
        _itens = itens;
        _erro = null;
        _carregando = false;
      });
    } catch (e) {
      if (!mounted || pedido != _pedido || e is NaoAutenticadoException) return;
      setState(() {
        _erro = mensagemDeErro(e);
        _carregando = false;
      });
    }
  }

  void _aoDigitar(String texto) {
    setState(() {}); // mostra/esconde o botao de limpar
    _esperaDigitacao?.cancel();
    _esperaDigitacao = Timer(const Duration(milliseconds: 400), () {
      if (texto.trim() == _busca) return;
      setState(() => _busca = texto.trim());
      _carregar();
    });
  }

  void _limparBusca() {
    _esperaDigitacao?.cancel();
    _campoBusca.clear();
    setState(() => _busca = '');
    _carregar();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: TextField(
            controller: _campoBusca,
            onChanged: _aoDigitar,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Buscar por descrição, valor ou pessoa',
              prefixIcon: const Icon(Icons.search),
              isDense: true,
              suffixIcon: _campoBusca.text.isEmpty && _busca.isEmpty
                  ? null
                  : IconButton(tooltip: 'Limpar', icon: const Icon(Icons.close), onPressed: _limparBusca),
            ),
          ),
        ),
        Expanded(child: _lista()),
      ],
    );
  }

  Widget _lista() {
    if (_carregando) return const Center(child: CircularProgressIndicator());

    final itens = _itens;
    final Widget conteudo;
    if (_erro != null || itens == null) {
      conteudo = MensagemErro(
        mensagem: _erro ?? 'Não foi possível carregar.',
        onTentarDeNovo: () {
          setState(() => _carregando = true);
          _carregar();
        },
      );
    } else if (itens.isEmpty) {
      conteudo = EstadoVazio(
        icone: _busca.isEmpty ? Icons.receipt_long_outlined : Icons.search_off,
        mensagem: _busca.isEmpty ? 'Nenhum lançamento neste mês.' : 'Nada encontrado para "$_busca".',
      );
    } else {
      conteudo = _Extrato(itens: itens, categorias: _categorias, onAbrir: widget.onAbrirTransacao);
    }

    return RefreshIndicator(
      onRefresh: () async {
        await AppScope.api(context).categorias(recarregar: true).catchError((_) => <Categoria>[]);
        await _carregar();
      },
      child: conteudo,
    );
  }
}

class _Extrato extends StatelessWidget {
  const _Extrato({required this.itens, required this.categorias, required this.onAbrir});

  final List<Transacao> itens;
  final Map<String, Categoria> categorias;
  final ValueChanged<Transacao> onAbrir;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final receitas = itens.where((t) => t.tipo == Tipo.receita).fold<double>(0, (s, t) => s + t.valor);
    final despesas = itens.where((t) => t.tipo == Tipo.despesa).fold<double>(0, (s, t) => s + t.valor);

    // Lista "achatada": um cabecalho (DateTime) antes do primeiro lancamento de cada dia.
    final linhas = <Object>[];
    DateTime? diaAtual;
    for (final t in itens) {
      if (t.data != diaAtual) {
        diaAtual = t.data;
        linhas.add(t.data);
      }
      linhas.add(t);
    }

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 96),
      itemCount: linhas.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Wrap(
              spacing: 12,
              children: [
                Text('${itens.length} ${itens.length == 1 ? 'lançamento' : 'lançamentos'}', style: tema.textTheme.bodySmall),
                Text('+ ${moeda(receitas)}', style: tema.textTheme.bodySmall?.copyWith(color: corReceita)),
                Text('− ${moeda(despesas)}', style: tema.textTheme.bodySmall?.copyWith(color: corDespesa)),
              ],
            ),
          );
        }
        final linha = linhas[i - 1];
        if (linha is DateTime) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text(
              diaPorExtenso(linha),
              style: tema.textTheme.labelLarge?.copyWith(color: tema.colorScheme.primary),
            ),
          );
        }
        final t = linha as Transacao;
        return TransacaoTile(transacao: t, categoria: categorias[t.categoria], onTap: () => onAbrir(t));
      },
    );
  }
}
