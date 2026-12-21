import 'package:material_ui/material_ui.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../auth/auth_controller.dart';
import '../ui/categoria_visual.dart';
import '../ui/formatos.dart';
import '../ui/preferencias.dart';
import '../ui/tema.dart';
import '../widgets/cartao_credito.dart';
import '../widgets/comuns.dart';
import '../widgets/visual.dart';

/// Atalhos da tela inicial -- quem abre o formulario e a casca (InicioTela).
enum Atalho { despesa, receita, cartao, buscar }

class PainelTela extends StatefulWidget {
  const PainelTela({
    super.key,
    required this.mes,
    required this.versao,
    required this.onMudarMes,
    required this.onAbrirTransacao,
    required this.onAtalho,
    required this.onVerTodas,
    required this.onVerCartoes,
    required this.onAbrirCartao,
  });

  final DateTime mes;
  final int versao;
  final ValueChanged<DateTime> onMudarMes;
  final ValueChanged<Transacao> onAbrirTransacao;
  final ValueChanged<Atalho> onAtalho;
  final VoidCallback onVerTodas;
  final VoidCallback onVerCartoes;
  final ValueChanged<String> onAbrirCartao;

  @override
  State<PainelTela> createState() => _PainelTelaState();
}

class _PainelTelaState extends State<PainelTela> {
  DadosPainel? _painel;
  List<ResumoCartao> _cartoes = [];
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
    if (anterior.mes != widget.mes || anterior.versao != widget.versao) _carregar();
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
        _cartoes = painel.cartoes.where((c) => c.ativo).toList();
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

  @override
  Widget build(BuildContext context) {
    final auth = AppScope.auth(context);
    final painel = _painel;
    final topo = MediaQuery.of(context).padding.top;

    return RefreshIndicator(
      edgeOffset: topo,
      onRefresh: () async {
        await AppScope.api(context).categorias(recarregar: true).catchError((_) => <Categoria>[]);
        await _carregar();
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        padding: EdgeInsets.fromLTRB(20, topo + 12, 20, 130),
        children: [
          _Cabecalho(
            nome: auth.usuario?.nome ?? painel?.nomeUsuario ?? '',
            onBuscar: () => widget.onAtalho(Atalho.buscar),
          ),
          const SizedBox(height: 28),
          if (_erro != null && painel == null)
            MensagemErro(
              mensagem: _erro!,
              onTentarDeNovo: () {
                setState(() => _carregando = true);
                _carregar();
              },
            )
          else if (_carregando && painel == null)
            const _CarregandoPainel()
          else if (painel != null) ...[
            Entrada(child: _Saldo(painel: painel, mes: widget.mes, onMudarMes: widget.onMudarMes)),
            const SizedBox(height: 28),
            Entrada(
              indice: 1,
              child: Row(
                children: [
                  for (final (icone, rotulo, atalho) in [
                    (Icons.north_east_rounded, 'Despesa', Atalho.despesa),
                    (Icons.south_west_rounded, 'Receita', Atalho.receita),
                    (Icons.credit_card_rounded, 'No cartão', Atalho.cartao),
                  ])
                    Expanded(
                      child: Center(
                        child: BotaoRedondo(
                          icone: icone,
                          rotulo: rotulo,
                          destaque: atalho == Atalho.despesa,
                          onTap: () => widget.onAtalho(atalho),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (_cartoes.isNotEmpty) ...[
              const SizedBox(height: _entreSecoes),
              Entrada(
                indice: 2,
                child: TituloSecao('Seus cartões', acao: 'Ver todos', onAcao: widget.onVerCartoes),
              ),
              Entrada(
                indice: 2,
                child: Carteira(
                  espacamento: 40,
                  onAbrir: widget.onAbrirCartao,
                  itens: [for (final c in _cartoes) itemCarteira(context, c)],
                ),
              ),
            ],
            if (painel.despesasPorCategoria.isNotEmpty) ...[
              const SizedBox(height: _entreSecoes),
              Entrada(indice: 3, child: const TituloSecao('Para onde foi o dinheiro')),
              Entrada(
                indice: 3,
                child: _CategoriasEmDestaque(itens: painel.despesasPorCategoria, categorias: _categorias),
              ),
            ],
            const SizedBox(height: _entreSecoes),
            Entrada(
              indice: 4,
              child: TituloSecao('Atividade recente', acao: 'Ver tudo', onAcao: widget.onVerTodas),
            ),
            Entrada(
              indice: 4,
              child: painel.recentes.isEmpty
                  ? Painel(
                      child: EstadoVazioCompacto(
                        icone: Icons.receipt_long_rounded,
                        mensagem: 'Nada lançado neste mês ainda.',
                      ),
                    )
                  : Painel(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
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
            ),
          ],
        ],
      ),
    );
  }
}

/// Item da carteira (frente: fatura atual; verso: limite e datas).
ItemCarteira itemCarteira(BuildContext context, ResumoCartao c) {
  final usado = c.limite == null || c.limite == 0 ? null : (c.limiteUsado / c.limite!).clamp(0.0, 1.0);
  final fatura = c.fatura;
  return ItemCarteira(
    id: c.id,
    frente: CartaoCredito(
      nome: c.nome,
      cor: c.cor,
      arquivado: !c.ativo,
      rotuloDestaque: 'Fatura de ${mesCurto(fatura.mes).toLowerCase()}',
      destaque: ValorMonetario(
        valor: fatura.total,
        estilo: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.8, color: Colors.white),
      ),
      rodape: prazoDaFatura(fatura),
      selo: SeloFatura(status: fatura.status),
    ),
    verso: VersoCartao(
      cor: c.cor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(c.nome, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              ),
              Icon(Icons.touch_app_rounded, size: 18, color: Colors.white.withValues(alpha: 0.7)),
            ],
          ),
          const Spacer(),
          if (c.limite != null) ...[
            Text('LIMITE DISPONÍVEL',
                style: TextStyle(fontSize: 10, letterSpacing: 1.5, color: Colors.white.withValues(alpha: 0.75))),
            ValorMonetario(
              valor: c.limiteDisponivel ?? 0,
              estilo: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Colors.white),
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: usado,
                minHeight: 6,
                color: Colors.white,
                backgroundColor: Colors.white.withValues(alpha: 0.22),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${valorVisivel(context, c.limiteUsado)} usados de ${valorVisivel(context, c.limite!)}',
              style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.85)),
            ),
          ] else
            Text('Sem limite cadastrado', style: TextStyle(color: Colors.white.withValues(alpha: 0.85))),
          const Spacer(),
          Row(
            children: [
              _DadoVerso(rotulo: 'Fecha', valor: 'dia ${dia2(c.diaFechamento)}'),
              const SizedBox(width: 22),
              _DadoVerso(rotulo: 'Vence', valor: 'dia ${dia2(c.diaVencimento)}'),
              const Spacer(),
              if (c.comprometido > 0)
                _DadoVerso(rotulo: 'Próximas', valor: valorVisivel(context, c.comprometido))
              else
                _DadoVerso(rotulo: 'Fatura', valor: mesCurto(fatura.mes, comAno: true)),
            ],
          ),
        ],
      ),
    ),
  );
}

class _DadoVerso extends StatelessWidget {
  const _DadoVerso({required this.rotulo, required this.valor});

  final String rotulo;
  final String valor;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(rotulo.toUpperCase(),
              style: TextStyle(fontSize: 9.5, letterSpacing: 1.3, color: Colors.white.withValues(alpha: 0.7))),
          const SizedBox(height: 2),
          Text(valor, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        ],
      );
}

class _Cabecalho extends StatelessWidget {
  const _Cabecalho({required this.nome, required this.onBuscar});

  final String nome;
  final VoidCallback onBuscar;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final prefs = PreferenciasScope.de(context);
    return Row(
      children: [
        Avatar(nome: nome),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(saudacao(), style: TextStyle(fontSize: 13, color: cores.textoMudo)),
              Text(
                primeiroNome(nome),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -0.3),
              ),
            ],
          ),
        ),
        BotaoIcone(
          icone: prefs.esconderValores ? Icons.visibility_off_rounded : Icons.visibility_rounded,
          dica: prefs.esconderValores ? 'Mostrar valores' : 'Esconder valores',
          onTap: prefs.alternarValores,
        ),
        const SizedBox(width: 8),
        BotaoIcone(icone: Icons.search_rounded, dica: 'Buscar', onTap: onBuscar),
      ],
    );
  }
}

/// Espaço vertical padrão entre as seções da tela inicial.
const double _entreSecoes = 32;

class _Saldo extends StatelessWidget {
  const _Saldo({required this.painel, required this.mes, required this.onMudarMes});

  final DadosPainel painel;
  final DateTime mes;
  final ValueChanged<DateTime> onMudarMes;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final resumo = painel.resumo;
    final variacao = resumo.saldo - painel.saldoAnterior;
    final subiu = variacao >= 0;
    final percentual = painel.saldoAnterior != 0 ? variacao / painel.saldoAnterior.abs() : null;
    final esconder = PreferenciasScope.de(context).esconderValores;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Sobrescrito('Saldo de ${mesPorExtensoCurto(mes)}')),
            MesCompacto(mes: mes, onMudar: onMudarMes),
          ],
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: ValorMonetario(
            valor: resumo.saldo,
            cor: resumo.saldo < 0 ? cores.perigo : null,
            estilo: const TextStyle(fontSize: 46, fontWeight: FontWeight.w700, letterSpacing: -1.8, height: 1.1),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            _Fluxo(rotulo: 'Entrou', valor: resumo.receitas, icone: Icons.south_west_rounded, cor: cores.receita),
            const SizedBox(width: 22),
            _Fluxo(rotulo: 'Saiu', valor: resumo.despesas, icone: Icons.north_east_rounded, cor: cores.despesa),
            const Spacer(),
            if (percentual != null && !esconder)
              Selo(
                texto: '${subiu ? '+' : '−'}${(percentual.abs() * 100).toStringAsFixed(1).replaceAll('.', ',')}%',
                cor: subiu ? cores.receita : cores.perigo,
                icone: subiu ? Icons.trending_up_rounded : Icons.trending_down_rounded,
              ),
          ],
        ),
      ],
    );
  }
}

/// "↙ Entrou / R$ 9.750,00" sem caixa, em linha com o outro.
class _Fluxo extends StatelessWidget {
  const _Fluxo({required this.rotulo, required this.valor, required this.icone, required this.cor});

  final String rotulo;
  final double valor;
  final IconData icone;
  final Color cor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icone, size: 14, color: cor),
            const SizedBox(width: 4),
            Text(rotulo, style: TextStyle(fontSize: 12, color: context.cores.textoMudo)),
          ],
        ),
        const SizedBox(height: 2),
        ValorMonetario(
          valor: valor,
          estilo: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: -0.3),
        ),
      ],
    );
  }
}

/// Barra empilhada com a fatia de cada categoria + as maiores em linha.
class _CategoriasEmDestaque extends StatelessWidget {
  const _CategoriasEmDestaque({required this.itens, required this.categorias});

  final List<CategoriaTotal> itens;
  final Map<String, Categoria> categorias;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final brilho = Theme.of(context).brightness;
    final total = itens.fold<double>(0, (s, i) => s + i.total);
    final principais = itens.take(4).toList();

    return Painel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 1200),
            curve: curvaSuave,
            builder: (context, t, _) => ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: SizedBox(
                height: 12,
                child: Row(
                  children: [
                    for (final item in itens)
                      Expanded(
                        flex: ((item.total / total) * 1000 * t).round().clamp(1, 1000),
                        child: Container(
                          margin: const EdgeInsets.only(right: 2),
                          color: corDaChave(categorias[item.categoria]?.cor, brilho),
                        ),
                      ),
                    if (t < 1) Expanded(flex: ((1 - t) * 1000).round().clamp(1, 1000), child: const SizedBox()),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          for (final item in principais)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  IconeCategoria(
                    icone: iconeDaChave(categorias[item.categoria]?.icone),
                    cor: corDaChave(categorias[item.categoria]?.cor, brilho),
                    tamanho: 36,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(item.categoria,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w500)),
                  ),
                  Text('${(item.total / total * 100).round()}%', style: TextStyle(color: cores.textoMudo, fontSize: 12.5)),
                  const SizedBox(width: 12),
                  Text(valorVisivel(context, item.total), style: const TextStyle(fontWeight: FontWeight.w600)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _CarregandoPainel extends StatelessWidget {
  const _CarregandoPainel();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Esqueleto(largura: 120, altura: 12),
        SizedBox(height: 12),
        Esqueleto(largura: 240, altura: 44, raio: 14),
        SizedBox(height: 14),
        Esqueleto(largura: 180, altura: 20),
        SizedBox(height: 22),
        Row(children: [
          Expanded(child: Esqueleto(altura: 62, raio: 20)),
          SizedBox(width: 10),
          Expanded(child: Esqueleto(altura: 62, raio: 20)),
        ]),
        SizedBox(height: 28),
        Esqueleto(altura: 200, raio: 22),
      ],
    );
  }
}
