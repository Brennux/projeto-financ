import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../auth/auth_controller.dart';
import '../ui/categoria_visual.dart';
import '../ui/formatos.dart';
import '../ui/tema.dart';
import '../widgets/comuns.dart';

class PainelTela extends StatefulWidget {
  const PainelTela({
    super.key,
    required this.mes,
    required this.versao,
    required this.onAbrirTransacao,
    required this.onVerTodas,
  });

  final DateTime mes;
  final int versao;
  final ValueChanged<Transacao> onAbrirTransacao;
  final VoidCallback onVerTodas;

  @override
  State<PainelTela> createState() => _PainelTelaState();
}

class _PainelTelaState extends State<PainelTela> {
  Painel? _painel;
  Map<String, Categoria> _categorias = {};
  String? _erro;
  bool _carregando = true;

  /// Descarta respostas antigas quando a pessoa troca de mes rapido.
  int _pedido = 0;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void didUpdateWidget(PainelTela anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.mes != widget.mes) {
      // Outro mes: nao deixa os numeros do mes anterior na tela enquanto carrega.
      _carregando = true;
      _erro = null;
      _carregar();
    } else if (anterior.versao != widget.versao) {
      _carregar();
    }
  }

  Future<void> _carregar() async {
    final pedido = ++_pedido;
    final api = AppScope.api(context);
    try {
      final categorias = await api.categorias();
      final painel = await api.painel(widget.mes);
      if (!mounted || pedido != _pedido) return;
      setState(() {
        _categorias = {for (final c in categorias) c.nome: c};
        _painel = painel;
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

  void _tentarDeNovo() {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    _carregar();
  }

  @override
  Widget build(BuildContext context) {
    if (_carregando) return const Center(child: CircularProgressIndicator());

    final painel = _painel;
    return RefreshIndicator(
      onRefresh: () async {
        await AppScope.api(context).categorias(recarregar: true).catchError((_) => <Categoria>[]);
        await _carregar();
      },
      child: _erro != null || painel == null
          ? MensagemErro(mensagem: _erro ?? 'Não foi possível carregar.', onTentarDeNovo: _tentarDeNovo)
          : _conteudo(context, painel),
    );
  }

  Widget _conteudo(BuildContext context, Painel painel) {
    final tema = Theme.of(context);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        if (painel.nomeUsuario.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text('Olá, ${primeiroNome(painel.nomeUsuario)}', style: tema.textTheme.headlineSmall),
          ),
        _CartaoSaldo(resumo: painel.resumo, saldoAnterior: painel.saldoAnterior),
        _Secao(
          titulo: 'Gastos por categoria',
          child: painel.despesasPorCategoria.isEmpty
              ? const _TextoVazio('Nenhuma despesa neste mês.')
              : _GastosPorCategoria(itens: painel.despesasPorCategoria, categorias: _categorias),
        ),
        if (painel.orcamentos.isNotEmpty)
          _Secao(
            titulo: 'Orçamentos',
            child: Column(children: [for (final o in painel.orcamentos) _LinhaOrcamento(orcamento: o)]),
          ),
        if (painel.tendencia.isNotEmpty)
          _Secao(titulo: 'Últimos meses', child: _GraficoTendencia(pontos: painel.tendencia)),
        _Secao(
          titulo: 'Lançamentos do mês',
          acao: TextButton(onPressed: widget.onVerTodas, child: const Text('Ver todos')),
          child: painel.recentes.isEmpty
              ? const _TextoVazio('Nada lançado neste mês ainda.')
              : Column(
                  children: [
                    for (final t in painel.recentes)
                      TransacaoTile(
                        transacao: t,
                        categoria: _categorias[t.categoria],
                        onTap: () => widget.onAbrirTransacao(t),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _CartaoSaldo extends StatelessWidget {
  const _CartaoSaldo({required this.resumo, required this.saldoAnterior});

  final Resumo resumo;
  final double saldoAnterior;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cores = tema.colorScheme;
    final diferenca = resumo.saldo - saldoAnterior;

    return Card(
      elevation: 0,
      color: cores.primaryContainer,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Saldo do mês', style: tema.textTheme.labelLarge?.copyWith(color: cores.onPrimaryContainer)),
            const SizedBox(height: 4),
            Text(
              moeda(resumo.saldo),
              style: tema.textTheme.headlineMedium?.copyWith(
                color: cores.onPrimaryContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (diferenca.abs() >= 0.01)
              Text(
                '${moeda(diferenca.abs())} ${diferenca > 0 ? 'acima' : 'abaixo'} do mês anterior',
                style: tema.textTheme.bodySmall?.copyWith(color: cores.onPrimaryContainer.withValues(alpha: 0.8)),
              ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _Indicador(rotulo: 'Receitas', valor: resumo.receitas, icone: Icons.south_west, cor: corReceita),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _Indicador(rotulo: 'Despesas', valor: resumo.despesas, icone: Icons.north_east, cor: corDespesa),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Indicador extends StatelessWidget {
  const _Indicador({required this.rotulo, required this.valor, required this.icone, required this.cor});

  final String rotulo;
  final double valor;
  final IconData icone;
  final Color cor;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: cor.withValues(alpha: 0.15),
            child: Icon(icone, size: 16, color: cor),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(rotulo, style: tema.textTheme.labelSmall),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(moeda(valor), style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Secao extends StatelessWidget {
  const _Secao({required this.titulo, required this.child, this.acao});

  final String titulo;
  final Widget child;
  final Widget? acao;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(titulo, style: Theme.of(context).textTheme.titleMedium)),
              if (acao != null) acao!,
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class _TextoVazio extends StatelessWidget {
  const _TextoVazio(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(texto, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
    );
  }
}

class _GastosPorCategoria extends StatelessWidget {
  const _GastosPorCategoria({required this.itens, required this.categorias});

  static const _maximo = 6;

  final List<CategoriaTotal> itens;
  final Map<String, Categoria> categorias;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final maior = itens.first.total;
    final total = itens.fold<double>(0, (soma, i) => soma + i.total);

    return Column(
      children: [
        for (final item in itens.take(_maximo))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Builder(builder: (context) {
              final categoria = categorias[item.categoria];
              final cor = corDaChave(categoria?.cor, tema.brightness);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(iconeDaChave(categoria?.icone), size: 18, color: cor),
                      const SizedBox(width: 8),
                      Expanded(child: Text(item.categoria, overflow: TextOverflow.ellipsis)),
                      Text(
                        '${(item.total / total * 100).round()}%',
                        style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                      ),
                      const SizedBox(width: 8),
                      Text(moeda(item.total), style: const TextStyle(fontWeight: FontWeight.w600)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    value: maior > 0 ? item.total / maior : 0,
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(3),
                    color: cor,
                    backgroundColor: cor.withValues(alpha: 0.12),
                  ),
                ],
              );
            }),
          ),
        if (itens.length > _maximo)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '+ ${itens.length - _maximo} categorias',
              style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
          ),
      ],
    );
  }
}

class _LinhaOrcamento extends StatelessWidget {
  const _LinhaOrcamento({required this.orcamento});

  final Orcamento orcamento;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cor = switch (orcamento.status) {
      StatusOrcamento.critical => corDespesa,
      StatusOrcamento.warning => const Color(0xFFEDA100),
      StatusOrcamento.good => tema.colorScheme.primary,
    };
    final restante = orcamento.limite - orcamento.gasto;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(orcamento.categoria, overflow: TextOverflow.ellipsis)),
              Text('${moeda(orcamento.gasto)} de ${moeda(orcamento.limite)}', style: tema.textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: orcamento.percentual.clamp(0, 1).toDouble(),
            minHeight: 6,
            borderRadius: BorderRadius.circular(3),
            color: cor,
            backgroundColor: cor.withValues(alpha: 0.12),
          ),
          const SizedBox(height: 4),
          Text(
            restante >= 0 ? 'Restam ${moeda(restante)}' : 'Passou ${moeda(-restante)} do limite',
            style: tema.textTheme.bodySmall?.copyWith(
              color: restante >= 0 ? tema.colorScheme.onSurfaceVariant : corDespesa,
            ),
          ),
        ],
      ),
    );
  }
}

/// Barras de receitas x despesas dos ultimos meses (sem biblioteca de grafico).
class _GraficoTendencia extends StatelessWidget {
  const _GraficoTendencia({required this.pontos});

  static const _alturaMaxima = 110.0;

  final List<PontoTendencia> pontos;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final maior = pontos.fold<double>(0, (m, p) => math.max(m, math.max(p.receitas, p.despesas)));

    Widget barra(double valor, Color cor) => Container(
          width: 10,
          height: maior > 0 ? math.max(2, valor / maior * _alturaMaxima) : 2,
          decoration: BoxDecoration(
            color: cor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
          ),
        );

    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final p in pontos)
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [barra(p.receitas, corReceita), const SizedBox(width: 3), barra(p.despesas, corDespesa)],
                    ),
                    const SizedBox(height: 6),
                    Text(p.mes, style: tema.textTheme.labelSmall),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _Legenda(cor: corReceita, texto: 'Receitas'),
            const SizedBox(width: 16),
            _Legenda(cor: corDespesa, texto: 'Despesas'),
          ],
        ),
      ],
    );
  }
}

class _Legenda extends StatelessWidget {
  const _Legenda({required this.cor, required this.texto});

  final Color cor;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: cor, borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 6),
        Text(texto, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}
