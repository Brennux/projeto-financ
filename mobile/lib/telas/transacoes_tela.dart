import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../auth/auth_controller.dart';
import '../ui/formatos.dart';
import '../ui/tema.dart';
import '../widgets/comuns.dart';
import '../widgets/visual.dart';

enum _Filtro { todos, despesas, receitas }

/// Extrato do mes, agrupado por dia, com busca e filtro por tipo.
class TransacoesTela extends StatefulWidget {
  const TransacoesTela({
    super.key,
    required this.mes,
    required this.versao,
    required this.onMudarMes,
    required this.onAbrirTransacao,
  });

  final DateTime mes;
  final int versao;
  final ValueChanged<DateTime> onMudarMes;
  final ValueChanged<Transacao> onAbrirTransacao;

  @override
  State<TransacoesTela> createState() => _TransacoesTelaState();
}

class _TransacoesTelaState extends State<TransacoesTela> {
  final _campoBusca = TextEditingController();
  Timer? _esperaDigitacao;
  String _busca = '';
  _Filtro _filtro = _Filtro.todos;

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
      setState(() => _carregando = true);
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
    FocusScope.of(context).unfocus();
    setState(() => _busca = '');
    _carregar();
  }

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final todos = _itens ?? const <Transacao>[];
    final itens = switch (_filtro) {
      _Filtro.todos => todos,
      _Filtro.despesas => todos.where((t) => t.tipo == Tipo.despesa).toList(),
      _Filtro.receitas => todos.where((t) => t.tipo == Tipo.receita).toList(),
    };

    // Agrupa por dia (a lista ja vem ordenada da mais recente).
    final dias = <DateTime, List<Transacao>>{};
    for (final t in itens) {
      (dias[t.data] ??= []).add(t);
    }

    return RefreshIndicator(
      edgeOffset: MediaQuery.of(context).padding.top,
      onRefresh: () async {
        await AppScope.api(context).categorias(recarregar: true).catchError((_) => <Categoria>[]);
        await _carregar();
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        slivers: [
          SliverToBoxAdapter(
            child: CabecalhoTela(
              titulo: 'Extrato',
              voltar: false,
              acoes: [MesCompacto(mes: widget.mes, onMudar: widget.onMudarMes)],
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(Espaco.margem, Espaco.topo, Espaco.margem, 0),
            sliver: SliverList.list(
              children: [
                SizedBox(
                  height: 48,
                  child: TextField(
                    controller: _campoBusca,
                    onChanged: _aoDigitar,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Buscar lançamentos',
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(999)),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(999),
                        borderSide: BorderSide(color: cores.borda),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(999),
                        borderSide: BorderSide(color: cores.primaria, width: 1.5),
                      ),
                      suffixIcon: _campoBusca.text.isEmpty && _busca.isEmpty
                          ? null
                          : IconButton(tooltip: 'Limpar', icon: const Icon(Icons.close_rounded, size: 20), onPressed: _limparBusca),
                    ),
                  ),
                ),
                const SizedBox(height: Espaco.bloco),
                Row(
                  children: [
                    Expanded(
                      child: _PilulaFiltro(
                        rotulo: 'Tudo',
                        ativo: _filtro == _Filtro.todos,
                        onTap: () => setState(() => _filtro = _Filtro.todos),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _PilulaFiltro(
                        rotulo: 'Saídas',
                        cor: cores.despesa,
                        ativo: _filtro == _Filtro.despesas,
                        onTap: () => setState(() => _filtro = _filtro == _Filtro.despesas ? _Filtro.todos : _Filtro.despesas),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _PilulaFiltro(
                        rotulo: 'Entradas',
                        cor: cores.receita,
                        ativo: _filtro == _Filtro.receitas,
                        onTap: () => setState(() => _filtro = _filtro == _Filtro.receitas ? _Filtro.todos : _Filtro.receitas),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (_carregando)
            SliverPadding(
              padding: const EdgeInsets.all(20),
              sliver: SliverList.list(
                children: [
                  for (var i = 0; i < 6; i++)
                    const Padding(padding: EdgeInsets.only(bottom: 10), child: Esqueleto(altura: 64, raio: 18)),
                ],
              ),
            )
          else if (_erro != null)
            SliverToBoxAdapter(
              child: MensagemErro(
                mensagem: _erro!,
                onTentarDeNovo: () {
                  setState(() => _carregando = true);
                  _carregar();
                },
              ),
            )
          else if (itens.isEmpty)
            SliverToBoxAdapter(
              child: EstadoVazio(
                icone: _busca.isEmpty ? Icons.receipt_long_rounded : Icons.search_off_rounded,
                mensagem: _busca.isEmpty ? 'Nenhum lançamento neste mês' : 'Nada encontrado para "$_busca"',
                detalhe: _busca.isEmpty ? 'Toque no + para lançar o primeiro.' : null,
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(Espaco.margem, 4, Espaco.margem, 130),
              sliver: SliverList.builder(
                itemCount: dias.length,
                itemBuilder: (context, i) {
                  final dia = dias.keys.elementAt(i);
                  final doDia = dias[dia]!;
                  return Entrada(
                    indice: i,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                            child: Text(
                              _rotuloDia(dia),
                              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: cores.textoMudo),
                            ),
                          ),
                          Painel(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Column(
                              children: [
                                for (final t in doDia)
                                  TransacaoTile(
                                    transacao: t,
                                    categoria: _categorias[t.categoria],
                                    onTap: () => widget.onAbrirTransacao(t),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  String _rotuloDia(DateTime dia) {
    final hoje = DateTime.now();
    final h = DateTime(hoje.year, hoje.month, hoje.day);
    if (dia == h) return 'Hoje';
    if (dia == h.subtract(const Duration(days: 1))) return 'Ontem';
    return diaPorExtenso(dia);
  }
}

/// Pílula de filtro: "Tudo" ou "Saídas R$ 3.821" -- tocar de novo volta pra tudo.
class _PilulaFiltro extends StatelessWidget {
  const _PilulaFiltro({required this.rotulo, required this.ativo, required this.onTap, this.cor});

  final String rotulo;
  final Color? cor;
  final bool ativo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final destaque = cor ?? cores.primaria;
    return Pressionavel(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: ativo ? destaque.withValues(alpha: 0.16) : cores.card.withValues(alpha: cores.escuro ? 0.6 : 0.9),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: ativo ? destaque.withValues(alpha: 0.6) : cores.borda),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (cor != null) ...[
              Container(width: 7, height: 7, decoration: BoxDecoration(color: cor, shape: BoxShape.circle)),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(rotulo, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ativo ? cores.texto : cores.textoMudo)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
