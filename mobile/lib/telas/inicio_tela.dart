import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../api/models.dart';
import '../widgets/navegacao.dart';
import '../widgets/visual.dart';
import 'analises_tela.dart';
import 'busca_tela.dart';
import 'cartao_detalhe_tela.dart';
import 'cartoes_tela.dart';
import 'mais_tela.dart';
import 'painel_tela.dart';
import 'transacao_form_tela.dart';
import 'transacoes_tela.dart';

const _abas = [
  ItemNavegacao(Icons.home_outlined, Icons.home_rounded, 'Início'),
  ItemNavegacao(Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'Extrato'),
  ItemNavegacao(Icons.credit_card_outlined, Icons.credit_card_rounded, 'Cartões'),
  ItemNavegacao(Icons.insights_outlined, Icons.insights_rounded, 'Análises'),
  ItemNavegacao(Icons.grid_view_outlined, Icons.grid_view_rounded, 'Mais'),
];

/// Casca do app logado: fundo vivo, abas e a barra flutuante com o "+".
class InicioTela extends StatefulWidget {
  const InicioTela({super.key});

  @override
  State<InicioTela> createState() => _InicioTelaState();
}

class _InicioTelaState extends State<InicioTela> {
  int _aba = 0;
  DateTime _mes = DateTime(DateTime.now().year, DateTime.now().month);

  /// Incrementa depois de salvar/excluir -- as abas recarregam.
  int _versao = 0;

  /// Abas ja abertas (as outras so montam quando visitadas).
  final _visitadas = <int>{0};

  void _irPara(int aba) {
    // Campo focado numa aba que vai sumir deixaria o teclado aberto.
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _aba = aba;
      _visitadas.add(aba);
    });
  }

  void _mudarMes(DateTime mes) => setState(() => _mes = mes);

  void _recarregar() => setState(() => _versao++);

  Future<void> _abrirFormulario({Transacao? transacao, Tipo? tipo, bool noCartao = false}) async {
    final mensagem = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        fullscreenDialog: transacao == null,
        builder: (_) => TransacaoFormTela(transacao: transacao, tipoInicial: tipo, noCartao: noCartao),
      ),
    );
    if (mensagem == null || !mounted) return;
    _recarregar();
    avisar(context, mensagem);
  }

  Future<void> _abrirBusca() async {
    final mudou = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const BuscaTela()));
    if (mudou == true) _recarregar();
  }

  Future<void> _abrirCartao(String id) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => CartaoDetalheTela(cartaoId: id)));
    if (mounted) _recarregar();
  }

  void _atalho(Atalho atalho) {
    switch (atalho) {
      case Atalho.despesa:
        _abrirFormulario(tipo: Tipo.despesa);
      case Atalho.receita:
        _abrirFormulario(tipo: Tipo.receita);
      case Atalho.cartao:
        _abrirFormulario(tipo: Tipo.despesa, noCartao: true);
      case Atalho.buscar:
        _abrirBusca();
    }
  }

  Widget _conteudoDaAba(int i) {
    if (!_visitadas.contains(i)) return const SizedBox.shrink();
    return switch (i) {
      0 => PainelTela(
          mes: _mes,
          versao: _versao,
          onMudarMes: _mudarMes,
          onAbrirTransacao: (t) => _abrirFormulario(transacao: t),
          onAtalho: _atalho,
          onVerTodas: () => _irPara(1),
          onVerCartoes: () => _irPara(2),
          onAbrirCartao: _abrirCartao,
        ),
      1 => TransacoesTela(
          mes: _mes,
          versao: _versao,
          onMudarMes: _mudarMes,
          onAbrirTransacao: (t) => _abrirFormulario(transacao: t),
        ),
      2 => CartoesTela(versao: _versao, onAbrirCartao: _abrirCartao, onMudou: _recarregar),
      3 => AnalisesTela(mes: _mes, versao: _versao, onMudarMes: _mudarMes),
      _ => MaisTela(onMudou: _recarregar),
    };
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: Theme.of(context).brightness == Brightness.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: PopScope(
        // Voltar no Android: primeiro volta pra aba Inicio, depois sai.
        canPop: _aba == 0,
        onPopInvokedWithResult: (saiu, _) {
          if (!saiu) _irPara(0);
        },
        child: Scaffold(
          backgroundColor: Colors.transparent,
          extendBody: true,
          body: FundoAmbiente(
            intensidade: _aba == 0 ? 1 : 0.6,
            child: Stack(
              children: [
                for (var i = 0; i < _abas.length; i++)
                  _AbaAnimada(ativa: i == _aba, child: _conteudoDaAba(i)),
                const FaixaStatus(),
                const FaixaInferior(),
              ],
            ),
          ),
          bottomNavigationBar: BarraNavegacao(
            itens: _abas,
            indice: _aba,
            onSelecionar: _irPara,
            onAdicionar: () => _abrirFormulario(),
          ),
        ),
      ),
    );
  }
}

/// Troca de aba com fade + leve zoom; as inativas ficam vivas (estado e
/// rolagem) mas fora da tela (Offstage) quando o fade termina.
///
/// O TickerMode que pausa as animacoes da aba inativa fica DENTRO do fade:
/// por fora ele congelava o proprio fade-out no meio e as abas ficavam
/// sobrepostas, meio transparentes.
class _AbaAnimada extends StatefulWidget {
  const _AbaAnimada({required this.ativa, required this.child});

  final bool ativa;
  final Widget child;

  @override
  State<_AbaAnimada> createState() => _AbaAnimadaState();
}

class _AbaAnimadaState extends State<_AbaAnimada> {
  /// false depois que o fade-out termina: tira a aba da pintura e do layout.
  late bool _visivel = widget.ativa;

  @override
  void didUpdateWidget(_AbaAnimada antigo) {
    super.didUpdateWidget(antigo);
    if (widget.ativa) _visivel = true;
  }

  @override
  Widget build(BuildContext context) {
    final ativa = widget.ativa;
    return Offstage(
      offstage: !_visivel,
      child: IgnorePointer(
        ignoring: !ativa,
        child: AnimatedOpacity(
          opacity: ativa ? 1 : 0,
          duration: Duration(milliseconds: ativa ? 320 : 140),
          curve: Curves.easeOut,
          onEnd: () {
            if (!widget.ativa && mounted) setState(() => _visivel = false);
          },
          child: AnimatedScale(
            scale: ativa ? 1 : 0.985,
            duration: const Duration(milliseconds: 380),
            curve: curvaSuave,
            child: TickerMode(
              enabled: ativa,
              child: ExcludeSemantics(excluding: !ativa, child: widget.child),
            ),
          ),
        ),
      ),
    );
  }
}
