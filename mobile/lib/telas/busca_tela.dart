import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../auth/auth_controller.dart';
import '../ui/categoria_visual.dart';
import '../ui/formatos.dart';
import '../ui/tema.dart';
import '../widgets/comuns.dart';
import '../widgets/visual.dart';
import 'categorias_tela.dart';
import 'household_tela.dart';
import 'orcamentos_tela.dart';
import 'recorrentes_tela.dart';
import 'whatsapp_tela.dart';

/// Espera depois da ultima tecla antes de ir ao servidor.
const _esperaDigitacao = Duration(milliseconds: 300);

/// Quantos atalhos de tela mostrar junto dos resultados (como o site).
const _maxAtalhos = 5;

/// Sugestoes da tela vazia: descricao, valor e data, como o site explica.
const _sugestoes = ['mercado', 'uber', '58,90', 'salário', 'ifood', 'aluguel'];

/// Busca de todo o app: transacoes, pessoas, categorias, recorrentes,
/// orcamentos e atalhos de telas. Espelha o BuscaGlobal do site.
///
/// Devolve `true` no pop se a pessoa abriu alguma tela de gestao (os dados
/// podem ter mudado); senao null.
class BuscaTela extends StatefulWidget {
  const BuscaTela({super.key});

  @override
  State<BuscaTela> createState() => _BuscaTelaState();
}

class _Atalho {
  const _Atalho(this.titulo, this.subtitulo, this.termos, this.icone, this.tela);

  final String titulo;
  final String subtitulo;

  /// Sinonimos que tambem acham o atalho ("casa" acha Household).
  final String termos;
  final IconData icone;
  final Widget Function() tela;
}

final _atalhos = [
  _Atalho('Categorias', 'Cores, ícones e palavras-chave', 'categoria palavras-chave cores icones', Icons.sell_rounded,
      () => const CategoriasTela()),
  _Atalho('Recorrentes', 'Lançamentos todo mês', 'fixos mensais assinaturas aluguel salario recorrencia',
      Icons.event_repeat_rounded, () => const RecorrentesTela()),
  _Atalho('Orçamentos', 'Limites por categoria', 'limites orcamento meta teto', Icons.savings_rounded, () {
    final agora = DateTime.now();
    return OrcamentosTela(mes: DateTime(agora.year, agora.month));
  }),
  _Atalho('WhatsApp', 'Lance gastos por mensagem', 'bot qr code vincular numero celular mensagem',
      Icons.chat_rounded, () => const WhatsAppTela()),
  _Atalho('Household', 'Quem divide as contas', 'casa convite membros pessoas familia', Icons.groups_rounded,
      () => const HouseholdTela()),
];

class _BuscaTelaState extends State<BuscaTela> {
  final _campo = TextEditingController();
  final _foco = FocusNode();
  Timer? _espera;

  /// O que esta digitado agora (sem espacos nas pontas).
  String _termo = '';

  /// Ultimo resultado recebido e o termo a que ele responde.
  ResultadoBusca? _dados;
  String? _termoDados;
  bool _carregando = false;
  String? _erro;
  int _pedido = 0;

  Map<String, Categoria> _categorias = const {};
  bool _mudou = false;

  @override
  void initState() {
    super.initState();
    _carregarCategorias();
  }

  @override
  void dispose() {
    _espera?.cancel();
    _campo.dispose();
    _foco.dispose();
    super.dispose();
  }

  Future<void> _carregarCategorias() async {
    try {
      final lista = await AppScope.api(context).categorias();
      if (mounted) setState(() => _categorias = {for (final c in lista) c.nome: c});
    } catch (_) {
      // So cor/icone: sem elas a busca funciona igual.
    }
  }

  void _aoDigitar(String texto) {
    final termo = texto.trim();
    _espera?.cancel();
    if (termo == _termo) {
      setState(() {}); // botao de limpar
      return;
    }
    setState(() {
      _termo = termo;
      _erro = null;
    });
    if (termo.isEmpty) {
      _pedido++;
      setState(() => _carregando = false);
      return;
    }
    _espera = Timer(_esperaDigitacao, () => _buscar(termo));
  }

  Future<void> _buscar(String termo) async {
    final pedido = ++_pedido;
    setState(() => _carregando = true);
    try {
      final dados = await AppScope.api(context).buscar(termo);
      if (!mounted || pedido != _pedido) return;
      setState(() {
        _dados = dados;
        _termoDados = termo;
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

  void _usarSugestao(String texto) {
    _campo.value = TextEditingValue(text: texto, selection: TextSelection.collapsed(offset: texto.length));
    _espera?.cancel();
    setState(() {
      _termo = texto;
      _erro = null;
    });
    _buscar(texto);
  }

  void _limpar() {
    _espera?.cancel();
    _campo.clear();
    _pedido++;
    setState(() {
      _termo = '';
      _carregando = false;
      _erro = null;
    });
    _foco.requestFocus();
  }

  Future<void> _abrir(Widget tela) async {
    _foco.unfocus();
    await Navigator.of(context).push(MaterialPageRoute<Object?>(builder: (_) => tela));
    _mudou = true;
  }

  void _voltar() => Navigator.of(context).pop(_mudou ? true : null);

  void _abrirTransacao(TransacaoBusca t) {
    _foco.unfocus();
    abrirFolha<void>(
      context,
      titulo: 'Lançamento',
      corpo: (contexto) => _DetalheTransacao(transacao: t, categoria: _categorias[t.categoria]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final topo = MediaQuery.of(context).padding.top;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: FundoAmbiente(
        intensidade: 0.5,
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(20, topo + 10, 20, 8),
              child: Row(
                children: [
                  BotaoIcone(icone: Icons.arrow_back_rounded, dica: 'Voltar', onTap: _voltar),
                  const SizedBox(width: 10),
                  Expanded(child: _campoBusca(cores)),
                ],
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                switchInCurve: curvaSuave,
                transitionBuilder: (filho, a) => FadeTransition(opacity: a, child: filho),
                child: ListView(
                  key: ValueKey(_termo.isEmpty),
                  physics: const BouncingScrollPhysics(),
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.fromLTRB(20, 10, 20, MediaQuery.of(context).padding.bottom + 32),
                  children: _termo.isEmpty ? _inicial(cores) : _resultados(cores),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _campoBusca(CoresApp cores) {
    final borda = OutlineInputBorder(
      borderRadius: BorderRadius.circular(999),
      borderSide: BorderSide(color: cores.borda),
    );
    return TextField(
      controller: _campo,
      focusNode: _foco,
      autofocus: true,
      onChanged: _aoDigitar,
      onSubmitted: (texto) {
        final termo = texto.trim();
        if (termo.isEmpty) return;
        _espera?.cancel();
        _buscar(termo);
      },
      textInputAction: TextInputAction.search,
      style: const TextStyle(fontSize: 15.5),
      decoration: InputDecoration(
        hintText: 'Buscar transações, categorias…',
        filled: true,
        fillColor: cores.card.withValues(alpha: cores.escuro ? 0.6 : 0.92),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        prefixIcon: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: _carregando
              ? Padding(
                  key: const ValueKey('carregando'),
                  padding: const EdgeInsets.all(14),
                  child: SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: cores.primaria),
                  ),
                )
              : Icon(Icons.search_rounded, key: const ValueKey('lupa'), color: cores.primaria),
        ),
        suffixIcon: _campo.text.isEmpty
            ? null
            : IconButton(tooltip: 'Limpar', icon: const Icon(Icons.close_rounded), onPressed: _limpar),
        border: borda,
        enabledBorder: borda,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: BorderSide(color: cores.primaria, width: 1.5),
        ),
      ),
    );
  }

  // ------------------------------------------------------------ sem termo

  List<Widget> _inicial(CoresApp cores) {
    return [
      Entrada(
        child: Painel(
          gradiente: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [cores.primaria.withValues(alpha: 0.20), cores.primaria2.withValues(alpha: 0.08)],
          ),
          child: Row(
            children: [
              IconeCategoria(icone: Icons.manage_search_rounded, cor: cores.primaria, tamanho: 50),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Encontre qualquer coisa',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, letterSpacing: -0.3),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Descrição, categoria, pessoa, valor (58,90) ou data (22/11).',
                      style: TextStyle(fontSize: 13, color: cores.textoMudo, height: 1.3),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 24),
      const Entrada(indice: 1, child: TituloSecao('Experimente')),
      Entrada(
        indice: 1,
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [for (final s in _sugestoes) _Sugestao(texto: s, onTap: () => _usarSugestao(s))],
        ),
      ),
      const SizedBox(height: Espaco.secao),
      const Entrada(indice: 2, child: TituloSecao('Ir para')),
      Entrada(
        indice: 2,
        child: Painel(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(children: [for (final a in _atalhos) _linhaAtalho(a, cores)]),
        ),
      ),
    ];
  }

  Widget _linhaAtalho(_Atalho a, CoresApp cores) => _LinhaResultado(
        icone: IconeCategoria(icone: a.icone, cor: cores.primaria, tamanho: 40),
        titulo: a.titulo,
        termo: _termo,
        subtitulo: a.subtitulo,
        direita: Icon(Icons.chevron_right_rounded, color: cores.textoMudo),
        onTap: () => _abrir(a.tela()),
      );

  // ------------------------------------------------------------ com termo

  List<Widget> _resultados(CoresApp cores) {
    final brilho = Theme.of(context).brightness;
    final dados = _dados;
    final atualizado = _termoDados == _termo;
    final atalhos = _atalhos.where((a) => _casaTexto('${a.titulo} ${a.termos}', _termo)).take(_maxAtalhos).toList();

    // Nada ainda para mostrar (primeira busca em andamento).
    if (dados == null) {
      if (_erro != null) {
        return [MensagemErro(mensagem: _erro!, onTentarDeNovo: () => _buscar(_termo))];
      }
      return [
        for (var i = 0; i < 5; i++)
          const Padding(padding: EdgeInsets.only(bottom: 10), child: Esqueleto(altura: 60, raio: 18)),
      ];
    }

    final grupos = <Widget>[];
    var indice = 0;

    void grupo(String titulo, int quantidade, List<Widget> linhas, {Widget? rodape}) {
      if (linhas.isEmpty) return;
      final i = indice++;
      grupos.add(
        Entrada(
          key: ValueKey('grupo-$titulo-$_termoDados'),
          indice: i,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
                  child: Row(
                    children: [
                      Sobrescrito(titulo),
                      const SizedBox(width: 6),
                      Text('$quantidade', style: TextStyle(fontSize: 11, color: cores.textoMudo.withValues(alpha: 0.7))),
                    ],
                  ),
                ),
                Painel(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(children: [...linhas, if (rodape != null) rodape]),
                ),
              ],
            ),
          ),
        ),
      );
    }

    String sinal(Tipo tipo) => tipo == Tipo.receita ? '+' : '−';
    TextStyle estiloValor(Tipo tipo) => TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 14,
          color: tipo == Tipo.receita ? cores.receita : cores.texto,
          fontFeatures: const [FontFeature.tabularFigures()],
        );

    final anoAtual = DateTime.now().year;

    grupo(
      'Transações',
      dados.totalTransacoes,
      [
        for (final t in dados.transacoes)
          _LinhaResultado(
            icone: IconeCategoria(
              icone: iconeDaChave(_categorias[t.categoria]?.icone),
              cor: corDaChave(_categorias[t.categoria]?.cor, brilho),
              tamanho: 40,
            ),
            titulo: t.titulo,
            termo: _termo,
            subtitulo: [
              t.categoria,
              if (t.autor != null) primeiroNome(t.autor!),
              t.data.year == anoAtual ? dataCurtaSemAno(t.data) : dataCurta(t.data),
            ].join(' · '),
            direita: Text('${sinal(t.tipo)} ${valorVisivel(context, t.valor)}', style: estiloValor(t.tipo)),
            onTap: () => _abrirTransacao(t),
          ),
      ],
      rodape: dados.totalTransacoes > dados.transacoes.length
          ? Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
              child: Row(
                children: [
                  Icon(Icons.filter_list_rounded, size: 16, color: cores.textoMudo),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Mostrando ${dados.transacoes.length} de ${dados.totalTransacoes} — '
                      'refine a busca para achar o resto.',
                      style: TextStyle(fontSize: 12.5, color: cores.textoMudo),
                    ),
                  ),
                ],
              ),
            )
          : null,
    );

    grupo('Pessoas', dados.pessoas.length, [
      for (final p in dados.pessoas)
        _LinhaResultado(
          icone: Avatar(nome: p.nome, tamanho: 40),
          titulo: p.nome,
          termo: _termo,
          subtitulo: 'Membro do household',
        ),
    ]);

    grupo('Categorias', dados.categorias.length, [
      for (final c in dados.categorias)
        _LinhaResultado(
          icone: IconeCategoria(icone: iconeDaChave(c.icone), cor: corDaChave(c.cor, brilho), tamanho: 40),
          titulo: c.nome,
          termo: _termo,
          subtitulo: 'Ver e editar categorias',
          direita: Icon(Icons.chevron_right_rounded, color: cores.textoMudo),
          onTap: () => _abrir(const CategoriasTela()),
        ),
    ]);

    grupo('Recorrentes', dados.recorrentes.length, [
      for (final r in dados.recorrentes)
        _LinhaResultado(
          icone: IconeCategoria(
            icone: Icons.event_repeat_rounded,
            cor: corDaChave(_categorias[r.categoria]?.cor, brilho),
            tamanho: 40,
          ),
          titulo: r.descricao.trim().isEmpty ? r.categoria : r.descricao,
          termo: _termo,
          subtitulo: '${r.categoria} · todo dia ${r.diaDoMes}',
          direita: Text('${sinal(r.tipo)} ${valorVisivel(context, r.valor)}', style: estiloValor(r.tipo)),
          onTap: () => _abrir(const RecorrentesTela()),
        ),
    ]);

    grupo('Orçamentos', dados.orcamentos.length, [
      for (final o in dados.orcamentos)
        _LinhaResultado(
          icone: IconeCategoria(
            icone: Icons.savings_rounded,
            cor: corDaChave(_categorias[o.categoria]?.cor, brilho),
            tamanho: 40,
          ),
          titulo: 'Orçamento de ${o.categoria}',
          termo: _termo,
          subtitulo: 'Limite de ${valorVisivel(context, o.limite)} por mês',
          direita: Icon(Icons.chevron_right_rounded, color: cores.textoMudo),
          onTap: () {
            final agora = DateTime.now();
            _abrir(OrcamentosTela(mes: DateTime(agora.year, agora.month)));
          },
        ),
    ]);

    grupo('Ir para', atalhos.length, [for (final a in atalhos) _linhaAtalho(a, cores)]);

    final semNada = grupos.isEmpty;
    return [
      if (_erro != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: _AvisoErro(mensagem: _erro!, onTentarDeNovo: () => _buscar(_termo)),
        ),
      if (semNada && atualizado && !_carregando)
        EstadoVazio(
          icone: Icons.search_off_rounded,
          mensagem: 'Nada encontrado para “$_termo”',
          detalhe: 'Tente outra palavra, um valor (ex.: 58,90) ou uma data (ex.: 22/11).',
        )
      else if (semNada)
        for (var i = 0; i < 4; i++)
          const Padding(padding: EdgeInsets.only(bottom: 10), child: Esqueleto(altura: 60, raio: 18))
      else
        // Resultado da busca anterior fica esmaecido enquanto a nova chega.
        AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: atualizado ? 1 : 0.55,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: grupos),
        ),
    ];
  }
}

// ---------------------------------------------------------------- pecas

class _Sugestao extends StatelessWidget {
  const _Sugestao({required this.texto, required this.onTap});

  final String texto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Pressionavel(
      onTap: onTap,
      escala: 0.93,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
        decoration: BoxDecoration(
          color: cores.card.withValues(alpha: cores.escuro ? 0.6 : 0.92),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: cores.borda),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.north_east_rounded, size: 14, color: cores.primaria),
            const SizedBox(width: 6),
            Text(texto, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}

/// Linha de resultado: icone, titulo com o trecho buscado destacado, detalhe e
/// algo a direita (valor ou seta).
class _LinhaResultado extends StatelessWidget {
  const _LinhaResultado({
    required this.icone,
    required this.titulo,
    required this.termo,
    this.subtitulo,
    this.direita,
    this.onTap,
  });

  final Widget icone;
  final String titulo;
  final String termo;
  final String? subtitulo;
  final Widget? direita;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Pressionavel(
      onTap: onTap,
      escala: 0.98,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        child: Row(
          children: [
            icone,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _TextoDestacado(
                    texto: titulo,
                    termo: termo,
                    estilo: TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: cores.texto),
                  ),
                  if (subtitulo != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitulo!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5, color: cores.textoMudo),
                    ),
                  ],
                ],
              ),
            ),
            if (direita != null) ...[const SizedBox(width: 10), direita!],
          ],
        ),
      ),
    );
  }
}

/// Texto com o trecho que casa com a busca marcado (sem diferenca de acento).
class _TextoDestacado extends StatelessWidget {
  const _TextoDestacado({required this.texto, required this.termo, required this.estilo});

  final String texto;
  final String termo;
  final TextStyle estilo;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final trecho = _trechoDestacado(texto, termo);
    if (trecho == null) return Text(texto, maxLines: 1, overflow: TextOverflow.ellipsis, style: estilo);
    final (inicio, fim) = trecho;
    return Text.rich(
      TextSpan(
        style: estilo,
        children: [
          TextSpan(text: texto.substring(0, inicio)),
          TextSpan(
            text: texto.substring(inicio, fim),
            style: TextStyle(
              color: cores.primaria,
              backgroundColor: cores.primaria.withValues(alpha: cores.escuro ? 0.16 : 0.12),
            ),
          ),
          TextSpan(text: texto.substring(fim)),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

/// Erro numa busca seguinte (ja ha resultados na tela).
class _AvisoErro extends StatelessWidget {
  const _AvisoErro({required this.mensagem, required this.onTentarDeNovo});

  final String mensagem;
  final VoidCallback onTentarDeNovo;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      decoration: BoxDecoration(
        color: cores.perigo.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cores.perigo.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.cloud_off_rounded, size: 18, color: cores.perigo),
          const SizedBox(width: 10),
          Expanded(child: Text(mensagem, style: TextStyle(fontSize: 13, color: cores.texto))),
          TextButton(onPressed: onTentarDeNovo, child: const Text('Tentar de novo')),
        ],
      ),
    );
  }
}

/// Conteudo da folha de uma transacao achada na busca.
class _DetalheTransacao extends StatelessWidget {
  const _DetalheTransacao({required this.transacao, required this.categoria});

  final TransacaoBusca transacao;
  final Categoria? categoria;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final t = transacao;
    final receita = t.tipo == Tipo.receita;
    final cor = corDaChave(categoria?.cor, Theme.of(context).brightness);

    Widget linha(IconData icone, String rotulo, String valor) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Icon(icone, size: 18, color: cores.textoMudo),
              const SizedBox(width: 12),
              Text(rotulo, style: TextStyle(fontSize: 13.5, color: cores.textoMudo)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  valor,
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(child: IconeCategoria(icone: iconeDaChave(categoria?.icone), cor: cor, tamanho: 64)),
        const SizedBox(height: 14),
        Center(
          child: Text(
            t.titulo,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: -0.3),
          ),
        ),
        const SizedBox(height: 6),
        Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: ValorMonetario(
              valor: receita ? t.valor : -t.valor,
              sinal: true,
              cor: receita ? cores.receita : cores.texto,
              estilo: const TextStyle(fontSize: 38, fontWeight: FontWeight.w700, letterSpacing: -1.2),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: Selo(
            texto: receita ? 'Receita' : 'Despesa',
            cor: receita ? cores.receita : cores.despesa,
            icone: receita ? Icons.south_west_rounded : Icons.north_east_rounded,
          ),
        ),
        const SizedBox(height: 20),
        Painel(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              linha(Icons.sell_rounded, 'Categoria', t.categoria),
              const Divider(indent: 16, endIndent: 16),
              linha(
                Icons.calendar_today_rounded,
                'Data',
                t.data.year == DateTime.now().year ? diaPorExtenso(t.data) : dataCurta(t.data),
              ),
              if (t.autor != null) ...[
                const Divider(indent: 16, endIndent: 16),
                linha(Icons.person_rounded, 'Lançado por', t.autor!),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Para editar, abra o lançamento no Extrato.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12.5, color: cores.textoMudo),
        ),
      ],
    );
  }
}

// ----------------------------------------------------------- correspondencia

const _comAcento = 'áàâãäéèêëíìîïóòôõöúùûüç';
const _semAcento = 'aaaaaeeeeiiiiooooouuuuc';

/// Minusculo e sem acento, mantendo o tamanho (os indices valem no original).
String _normalizar(String texto) {
  final saida = StringBuffer();
  for (final c in texto.split('')) {
    final minusculo = c.toLowerCase();
    if (minusculo.length != 1) {
      saida.write(c);
      continue;
    }
    final i = _comAcento.indexOf(minusculo);
    saida.write(i >= 0 ? _semAcento[i] : minusculo);
  }
  return saida.toString();
}

List<String> _palavras(String termo) =>
    _normalizar(termo).split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();

/// Todas as palavras do termo aparecem no texto (como casaTexto no site).
bool _casaTexto(String texto, String termo) {
  final palavras = _palavras(termo);
  if (palavras.isEmpty) return true;
  final alvo = _normalizar(texto);
  return palavras.every(alvo.contains);
}

/// Onde marcar: o termo inteiro, senao a maior palavra dele que aparecer.
(int, int)? _trechoDestacado(String texto, String termo) {
  final alvo = _normalizar(texto);
  final inteiro = _normalizar(termo.trim());
  if (inteiro.isEmpty) return null;
  var i = alvo.indexOf(inteiro);
  if (i >= 0) return (i, i + inteiro.length);
  final palavras = _palavras(termo)..sort((a, b) => b.length.compareTo(a.length));
  for (final p in palavras) {
    i = alvo.indexOf(p);
    if (i >= 0) return (i, i + p.length);
  }
  return null;
}
