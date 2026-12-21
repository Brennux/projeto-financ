/// Modelos das telas de gestao (cartoes, recorrentes, orcamentos, household,
/// WhatsApp, busca). Contratos em src/app/api/mobile/* e src/lib/api/mobile.ts.
library;

import 'models.dart';

double _n(Object? v) => v is num ? v.toDouble() : 0;
double? _nOpc(Object? v) => v is num ? v.toDouble() : null;

List<T> _l<T>(Object? v, T Function(Map<String, dynamic>) f) =>
    v is List ? v.map((e) => f(e as Map<String, dynamic>)).toList() : <T>[];

/// "2026-12" -> DateTime(2026, 12).
DateTime mesDaChave(String chave) {
  final partes = chave.split('-');
  return DateTime(int.parse(partes[0]), int.parse(partes[1]));
}

/// Instante real (pagaEm, expiraEm) no fuso do aparelho.
DateTime? _instante(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;

// --------------------------------------------------------------- cartoes

enum StatusFatura {
  aberta('Aberta'),
  fechada('Fechada'),
  vencida('Vencida'),
  paga('Paga');

  const StatusFatura(this.rotulo);

  final String rotulo;

  static StatusFatura de(Object? v) => StatusFatura.values.firstWhere((s) => s.name == v, orElse: () => aberta);
}

class FaturaResumo {
  /// Mes do VENCIMENTO -- identifica a fatura.
  final DateTime mes;
  final String chave;

  /// Pode ser negativo (estorno).
  final double total;
  final DateTime fechamento;
  final DateTime vencimento;
  final StatusFatura status;

  FaturaResumo.criar({
    required this.chave,
    required this.total,
    required this.fechamento,
    required this.vencimento,
    required this.status,
  }) : mes = mesDaChave(chave);

  factory FaturaResumo.fromJson(Map<String, dynamic> j) => FaturaResumo.criar(
        chave: j['mes'] as String,
        total: _n(j['total']),
        fechamento: dataDoServidor(j['fechamento'] as String),
        vencimento: dataDoServidor(j['vencimento'] as String),
        status: StatusFatura.de(j['status']),
      );
}

/// Cartao com a situacao de hoje (lista de cartoes, carteira da tela inicial).
class ResumoCartao {
  const ResumoCartao({
    required this.id,
    required this.nome,
    required this.cor,
    required this.limite,
    required this.diaFechamento,
    required this.diaVencimento,
    required this.ativo,
    required this.faturaAtual,
    required this.aPagar,
    required this.limiteUsado,
    required this.proximas,
    required this.limiteDisponivel,
    required this.comprometido,
  });

  final String id;
  final String nome;
  final String cor;
  final double? limite;
  final int diaFechamento;
  final int diaVencimento;

  /// false = arquivado.
  final bool ativo;

  /// A que recebe as compras de hoje.
  final FaturaResumo faturaAtual;

  /// Fatura anterior fechada/vencida ainda nao paga.
  final FaturaResumo? aPagar;
  final double limiteUsado;
  final List<FaturaResumo> proximas;
  final double? limiteDisponivel;

  /// Soma das parcelas que ja caem nas proximas faturas.
  final double comprometido;

  /// A que o site mostra em destaque: a pagar, se houver; senao a atual.
  FaturaResumo get fatura => aPagar ?? faturaAtual;

  Cartao get comoCartao => Cartao(
        id: id,
        nome: nome,
        cor: cor,
        limite: limite,
        diaFechamento: diaFechamento,
        diaVencimento: diaVencimento,
      );

  factory ResumoCartao.fromJson(Map<String, dynamic> j) => ResumoCartao(
        id: j['id'] as String,
        nome: j['nome'] as String,
        cor: j['cor'] as String,
        limite: _nOpc(j['limite']),
        diaFechamento: j['diaFechamento'] as int,
        diaVencimento: j['diaVencimento'] as int,
        ativo: j['ativo'] as bool? ?? true,
        faturaAtual: FaturaResumo.fromJson(j['faturaAtual'] as Map<String, dynamic>),
        aPagar: j['aPagar'] is Map<String, dynamic> ? FaturaResumo.fromJson(j['aPagar'] as Map<String, dynamic>) : null,
        limiteUsado: _n(j['limiteUsado']),
        proximas: _l(j['proximas'], FaturaResumo.fromJson),
        limiteDisponivel: _nOpc(j['limiteDisponivel']),
        comprometido: _n(j['comprometido']),
      );
}

class LancamentoFatura {
  const LancamentoFatura({
    required this.id,
    required this.tipo,
    required this.valor,
    required this.categoria,
    required this.descricao,
    required this.dataCompra,
    this.parcelaNumero,
    this.parcelaTotal,
    this.autorNome,
  });

  final String id;

  /// Receita = estorno (entra subtraindo).
  final Tipo tipo;
  final double valor;
  final String categoria;
  final String? descricao;
  final DateTime dataCompra;
  final int? parcelaNumero;
  final int? parcelaTotal;
  final String? autorNome;

  String get titulo => (descricao?.trim().isNotEmpty ?? false) ? descricao!.trim() : categoria;

  factory LancamentoFatura.fromJson(Map<String, dynamic> j) => LancamentoFatura(
        id: j['id'] as String,
        tipo: Tipo.de(j['tipo'] as String),
        valor: _n(j['valor']),
        categoria: j['categoria'] as String,
        descricao: j['descricao'] as String?,
        dataCompra: dataDoServidor(j['dataCompra'] as String),
        parcelaNumero: j['parcelaNumero'] as int?,
        parcelaTotal: j['parcelaTotal'] as int?,
        autorNome: (j['autor'] as Map<String, dynamic>?)?['nome'] as String?,
      );
}

class DetalheFatura {
  const DetalheFatura({
    required this.chave,
    required this.inicio,
    required this.fim,
    required this.fechamento,
    required this.vencimento,
    required this.status,
    required this.pagaEm,
    required this.total,
    required this.lancamentos,
  });

  final String chave;
  final DateTime inicio;
  final DateTime fim;
  final DateTime fechamento;
  final DateTime vencimento;
  final StatusFatura status;
  final DateTime? pagaEm;
  final double total;
  final List<LancamentoFatura> lancamentos;

  DateTime get mes => mesDaChave(chave);

  /// O site so oferece "pagar" depois que fecha e se ha o que pagar.
  bool get podeMarcarPaga => status != StatusFatura.aberta && total > 0;

  factory DetalheFatura.fromJson(Map<String, dynamic> j) => DetalheFatura(
        chave: j['mes'] as String,
        inicio: dataDoServidor(j['inicio'] as String),
        fim: dataDoServidor(j['fim'] as String),
        fechamento: dataDoServidor(j['fechamento'] as String),
        vencimento: dataDoServidor(j['vencimento'] as String),
        status: StatusFatura.de(j['status']),
        pagaEm: _instante(j['pagaEm']),
        total: _n(j['total']),
        lancamentos: _l(j['lancamentos'], LancamentoFatura.fromJson),
      );
}

class DetalheCartao {
  const DetalheCartao({
    required this.cartao,
    required this.fatura,
    required this.mesAtual,
    required this.anterior,
    required this.proxima,
    required this.ehAtual,
    required this.temLancamentos,
  });

  final ResumoCartao cartao;
  final DetalheFatura fatura;
  final String mesAtual;
  final String anterior;
  final String proxima;
  final bool ehAtual;

  /// false = pode excluir; true = so arquivar.
  final bool temLancamentos;

  factory DetalheCartao.fromJson(Map<String, dynamic> j) {
    final nav = j['navegacao'] as Map<String, dynamic>;
    return DetalheCartao(
      cartao: ResumoCartao.fromJson(j['cartao'] as Map<String, dynamic>),
      fatura: DetalheFatura.fromJson(j['fatura'] as Map<String, dynamic>),
      mesAtual: nav['mesAtual'] as String,
      anterior: nav['anterior'] as String,
      proxima: nav['proxima'] as String,
      ehAtual: nav['ehAtual'] as bool? ?? false,
      temLancamentos: j['temLancamentos'] as bool? ?? true,
    );
  }
}

// ----------------------------------------------------------- recorrentes

class Recorrente {
  const Recorrente({
    required this.id,
    required this.tipo,
    required this.valor,
    required this.categoria,
    required this.descricao,
    required this.diaDoMes,
    required this.proximaData,
    required this.ativo,
    this.autor,
  });

  final String id;
  final Tipo tipo;
  final double valor;
  final String categoria;
  final String descricao;
  final int diaDoMes;
  final DateTime proximaData;
  final bool ativo;
  final String? autor;

  factory Recorrente.fromJson(Map<String, dynamic> j) => Recorrente(
        id: j['id'] as String,
        tipo: Tipo.de(j['tipo'] as String),
        valor: _n(j['valor']),
        categoria: j['categoria'] as String,
        descricao: j['descricao'] as String? ?? '',
        diaDoMes: j['diaDoMes'] as int,
        proximaData: dataDoServidor(j['proximaData'] as String),
        ativo: j['ativo'] as bool? ?? true,
        autor: j['autor'] as String?,
      );
}

// ------------------------------------------------------------ orcamentos

class TotalOrcamentos {
  const TotalOrcamentos({required this.limite, required this.gasto, required this.percentual, required this.status});

  final double limite;
  final double gasto;
  final double percentual;

  /// null = nenhum limite definido.
  final StatusOrcamento? status;

  factory TotalOrcamentos.fromJson(Map<String, dynamic> j) => TotalOrcamentos(
        limite: _n(j['limite']),
        gasto: _n(j['gasto']),
        percentual: _n(j['percentual']),
        status: j['status'] == null
            ? null
            : StatusOrcamento.values.firstWhere((s) => s.name == j['status'], orElse: () => StatusOrcamento.good),
      );
}

class OrcamentosDoMes {
  const OrcamentosDoMes({required this.orcamentos, required this.total, required this.categoriasSemOrcamento});

  final List<Orcamento> orcamentos;
  final TotalOrcamentos total;
  final List<String> categoriasSemOrcamento;

  factory OrcamentosDoMes.fromJson(Map<String, dynamic> j) => OrcamentosDoMes(
        orcamentos: _l(j['orcamentos'], Orcamento.fromJson),
        total: TotalOrcamentos.fromJson(j['total'] as Map<String, dynamic>),
        categoriasSemOrcamento: (j['categoriasSemOrcamento'] as List?)?.cast<String>() ?? const [],
      );
}

class GastoPessoa {
  const GastoPessoa({required this.userId, required this.nome, required this.total});

  final String? userId;
  final String nome;
  final double total;

  factory GastoPessoa.fromJson(Map<String, dynamic> j) =>
      GastoPessoa(userId: j['userId'] as String?, nome: j['nome'] as String, total: _n(j['total']));
}

// ------------------------------------------------------------- household

class Membro {
  const Membro({required this.id, required this.nome, required this.email, required this.voce});

  final String id;
  final String nome;
  final String email;
  final bool voce;

  factory Membro.fromJson(Map<String, dynamic> j) => Membro(
        id: j['id'] as String,
        nome: j['nome'] as String,
        email: j['email'] as String,
        voce: j['voce'] as bool? ?? false,
      );
}

class Household {
  const Household({required this.id, required this.nome, required this.membros});

  final String id;
  final String nome;
  final List<Membro> membros;

  factory Household.fromJson(Map<String, dynamic> j) =>
      Household(id: j['id'] as String, nome: j['nome'] as String, membros: _l(j['membros'], Membro.fromJson));
}

class Convite {
  const Convite({required this.url, required this.expiraEm});

  final String url;
  final DateTime? expiraEm;

  factory Convite.fromJson(Map<String, dynamic> j) =>
      Convite(url: j['url'] as String, expiraEm: _instante(j['expiraEm']));
}

// -------------------------------------------------------------- whatsapp

enum StatusBot {
  pending,
  connecting,
  qrReady,
  connected,
  disconnected,
  loggedOut;

  static StatusBot de(Object? v) => switch (v) {
        'connected' => connected,
        'disconnected' => disconnected,
        'logged_out' => loggedOut,
        'qr_ready' => qrReady,
        'connecting' => connecting,
        _ => pending,
      };

  String get rotulo => switch (this) {
        connected => 'Bot conectado',
        disconnected => 'Bot reconectando',
        loggedOut => 'Bot desconectado',
        _ => 'Conectando bot',
      };
}

class InfoWhatsApp {
  const InfoWhatsApp({
    required this.vinculado,
    required this.telefone,
    required this.vinculadoEm,
    required this.statusBot,
    required this.numeroBot,
  });

  final bool vinculado;
  final String? telefone;
  final DateTime? vinculadoEm;
  final StatusBot statusBot;

  /// Formatado pra exibir ("+55 94 93300-5887"); null se nao configurado.
  final String? numeroBot;

  factory InfoWhatsApp.fromJson(Map<String, dynamic> j) {
    final v = j['vinculo'] as Map<String, dynamic>? ?? const {};
    final bot = j['bot'] as Map<String, dynamic>? ?? const {};
    return InfoWhatsApp(
      vinculado: v['linked'] as bool? ?? false,
      telefone: v['telefone'] as String?,
      vinculadoEm: _instante(v['linkedAt']),
      statusBot: StatusBot.de(bot['status']),
      numeroBot: j['numeroBot'] as String?,
    );
  }
}

class CodigoWhatsApp {
  const CodigoWhatsApp({required this.codigo, required this.expiraEm, required this.link});

  final String codigo;
  final DateTime expiraEm;

  /// wa.me com o codigo ja digitado; null sem numero do bot configurado.
  final String? link;

  factory CodigoWhatsApp.fromJson(Map<String, dynamic> j) => CodigoWhatsApp(
        codigo: j['code'] as String,
        expiraEm: _instante(j['expiraEm']) ?? DateTime.now().add(const Duration(minutes: 10)),
        link: j['link'] as String?,
      );
}

// ----------------------------------------------------------------- busca

class ResultadoBusca {
  const ResultadoBusca({
    required this.transacoes,
    required this.totalTransacoes,
    required this.categorias,
    required this.recorrentes,
    required this.orcamentos,
    required this.pessoas,
  });

  final List<TransacaoBusca> transacoes;
  final int totalTransacoes;
  final List<({String id, String nome, String cor, String icone})> categorias;
  final List<({String id, String descricao, String categoria, double valor, Tipo tipo, int diaDoMes})> recorrentes;
  final List<({String id, String categoria, double limite})> orcamentos;
  final List<({String id, String nome})> pessoas;

  bool get vazio =>
      transacoes.isEmpty && categorias.isEmpty && recorrentes.isEmpty && orcamentos.isEmpty && pessoas.isEmpty;

  factory ResultadoBusca.fromJson(Map<String, dynamic> j) => ResultadoBusca(
        transacoes: _l(j['transacoes'], TransacaoBusca.fromJson),
        totalTransacoes: j['totalTransacoes'] as int? ?? 0,
        categorias: _l(
          j['categorias'],
          (c) => (id: c['id'] as String, nome: c['nome'] as String, cor: c['cor'] as String, icone: c['icone'] as String),
        ),
        recorrentes: _l(
          j['recorrentes'],
          (r) => (
            id: r['id'] as String,
            descricao: r['descricao'] as String? ?? '',
            categoria: r['categoria'] as String,
            valor: _n(r['valor']),
            tipo: Tipo.de(r['tipo'] as String),
            diaDoMes: r['diaDoMes'] as int,
          ),
        ),
        orcamentos: _l(
          j['orcamentos'],
          (o) => (id: o['id'] as String, categoria: o['categoria'] as String, limite: _n(o['limite'])),
        ),
        pessoas: _l(j['pessoas'], (p) => (id: p['id'] as String, nome: p['nome'] as String)),
      );
}

class TransacaoBusca {
  const TransacaoBusca({
    required this.id,
    required this.descricao,
    required this.categoria,
    required this.valor,
    required this.tipo,
    required this.data,
    this.autor,
  });

  final String id;
  final String? descricao;
  final String categoria;
  final double valor;
  final Tipo tipo;
  final DateTime data;
  final String? autor;

  String get titulo => (descricao?.trim().isNotEmpty ?? false) ? descricao!.trim() : categoria;

  factory TransacaoBusca.fromJson(Map<String, dynamic> j) => TransacaoBusca(
        id: j['id'] as String,
        descricao: j['descricao'] as String?,
        categoria: j['categoria'] as String,
        valor: _n(j['valor']),
        tipo: Tipo.de(j['tipo'] as String),
        data: dataDoServidor(j['data'] as String),
        autor: j['autor'] as String?,
      );
}
