/// Modelos das respostas da API (ver src/app/api/mobile/* no Next.js).
library;

import 'models_gestao.dart';

export 'models_gestao.dart';

enum Tipo {
  despesa,
  receita;

  static Tipo de(String valor) => valor == 'receita' ? Tipo.receita : Tipo.despesa;
}

/// Colunas `@db.Date` chegam como meia-noite UTC ("2026-12-10T00:00:00.000Z").
/// O dia certo e o do UTC -- converter pro fuso local voltaria um dia no Brasil.
DateTime dataDoServidor(String iso) {
  final utc = DateTime.parse(iso).toUtc();
  return DateTime(utc.year, utc.month, utc.day);
}

DateTime? _dataOpcional(Object? valor) => valor is String ? dataDoServidor(valor) : null;

double _numero(Object? valor) => valor is num ? valor.toDouble() : 0;

class Usuario {
  const Usuario({required this.id, required this.nome, required this.email});

  final String id;
  final String nome;
  final String email;

  factory Usuario.fromJson(Map<String, dynamic> json) =>
      Usuario(id: json['id'] as String, nome: json['nome'] as String, email: json['email'] as String);

  Map<String, dynamic> toJson() => {'id': id, 'nome': nome, 'email': email};
}

class Transacao {
  const Transacao({
    required this.id,
    required this.tipo,
    required this.valor,
    required this.categoria,
    required this.descricao,
    required this.data,
    required this.origem,
    this.autorNome,
    this.cartaoId,
    this.cartaoNome,
    this.cartaoCor,
    this.dataCompra,
    this.parcelamentoId,
    this.parcelaNumero,
    this.parcelaTotal,
  });

  final String id;
  final Tipo tipo;
  final double valor;
  final String categoria;
  final String? descricao;

  /// No cartao, e o vencimento da fatura em que a compra (ou parcela) cai.
  final DateTime data;
  final String origem;
  final String? autorNome;
  final String? cartaoId;
  final String? cartaoNome;
  final String? cartaoCor;

  /// Data real da compra (cartao/parcelado); null = a propria [data].
  final DateTime? dataCompra;
  final String? parcelamentoId;
  final int? parcelaNumero;
  final int? parcelaTotal;

  bool get noCartao => cartaoId != null;
  bool get parcelada => parcelamentoId != null;

  /// Cartao e parcelado: a data e calculada pelo servidor, nao se edita.
  bool get dataEditavel => !noCartao && !parcelada;

  String get titulo => (descricao?.trim().isNotEmpty ?? false) ? descricao!.trim() : categoria;

  factory Transacao.fromJson(Map<String, dynamic> json) {
    final autor = json['autor'] as Map<String, dynamic>?;
    final cartao = json['cartao'] as Map<String, dynamic>?;
    return Transacao(
      id: json['id'] as String,
      tipo: Tipo.de(json['tipo'] as String),
      valor: _numero(json['valor']),
      categoria: json['categoria'] as String,
      descricao: json['descricao'] as String?,
      data: dataDoServidor(json['data'] as String),
      origem: json['origem'] as String? ?? 'manual',
      autorNome: autor?['nome'] as String?,
      cartaoId: cartao?['id'] as String?,
      cartaoNome: cartao?['nome'] as String?,
      cartaoCor: cartao?['cor'] as String?,
      dataCompra: _dataOpcional(json['dataCompra']),
      parcelamentoId: json['parcelamentoId'] as String?,
      parcelaNumero: json['parcelaNumero'] as int?,
      parcelaTotal: json['parcelaTotal'] as int?,
    );
  }
}

class Categoria {
  const Categoria({
    required this.id,
    required this.nome,
    required this.tipos,
    required this.cor,
    required this.icone,
    required this.sistema,
    this.palavrasChave = const [],
    this.uso = 0,
  });

  final String id;
  final String nome;
  final List<Tipo> tipos;

  /// Palavras que o bot do WhatsApp usa pra cair nesta categoria.
  final List<String> palavrasChave;

  /// Quantos lancamentos usam esta categoria.
  final int uso;

  /// Chave da paleta fixa (ver ui/categoria_visual.dart).
  final String cor;

  /// Chave do conjunto fixo de icones (ver ui/categoria_visual.dart).
  final String icone;
  final bool sistema;

  bool aceita(Tipo tipo) => tipos.contains(tipo);

  factory Categoria.fromJson(Map<String, dynamic> json) => Categoria(
        id: json['id'] as String,
        nome: json['nome'] as String,
        tipos: (json['tipos'] as List).map((t) => Tipo.de(t as String)).toList(),
        cor: json['cor'] as String,
        icone: json['icone'] as String,
        sistema: json['sistema'] as bool? ?? false,
        palavrasChave: (json['palavrasChave'] as List?)?.cast<String>() ?? const [],
        uso: json['uso'] as int? ?? 0,
      );
}

class Cartao {
  const Cartao({
    required this.id,
    required this.nome,
    required this.cor,
    required this.limite,
    required this.diaFechamento,
    required this.diaVencimento,
  });

  final String id;
  final String nome;
  final String cor;
  final double? limite;
  final int diaFechamento;
  final int diaVencimento;

  factory Cartao.fromJson(Map<String, dynamic> json) => Cartao(
        id: json['id'] as String,
        nome: json['nome'] as String,
        cor: json['cor'] as String,
        limite: json['limite'] == null ? null : _numero(json['limite']),
        diaFechamento: json['diaFechamento'] as int,
        diaVencimento: json['diaVencimento'] as int,
      );
}

class Resumo {
  const Resumo({required this.receitas, required this.despesas, required this.saldo});

  final double receitas;
  final double despesas;
  final double saldo;

  factory Resumo.fromJson(Map<String, dynamic> json) => Resumo(
        receitas: _numero(json['receitas']),
        despesas: _numero(json['despesas']),
        saldo: _numero(json['saldo']),
      );
}

class CategoriaTotal {
  const CategoriaTotal({required this.categoria, required this.total});

  final String categoria;
  final double total;

  factory CategoriaTotal.fromJson(Map<String, dynamic> json) =>
      CategoriaTotal(categoria: json['categoria'] as String, total: _numero(json['total']));
}

enum StatusOrcamento { good, warning, critical }

class Orcamento {
  const Orcamento({
    required this.id,
    required this.categoria,
    required this.limite,
    required this.gasto,
    required this.percentual,
    required this.status,
  });

  final String id;
  final String categoria;
  final double limite;
  final double gasto;

  /// 1.0 = 100% do limite.
  final double percentual;
  final StatusOrcamento status;

  factory Orcamento.fromJson(Map<String, dynamic> json) => Orcamento(
        id: json['id'] as String,
        categoria: json['categoria'] as String,
        limite: _numero(json['limite']),
        gasto: _numero(json['gasto']),
        percentual: _numero(json['percentual']),
        status: StatusOrcamento.values.firstWhere(
          (s) => s.name == json['status'],
          orElse: () => StatusOrcamento.good,
        ),
      );
}

class PontoTendencia {
  const PontoTendencia({required this.mes, required this.despesas, required this.receitas});

  /// Rotulo ja formatado pelo servidor ("dez/26").
  final String mes;
  final double despesas;
  final double receitas;

  factory PontoTendencia.fromJson(Map<String, dynamic> json) => PontoTendencia(
        mes: json['mes'] as String,
        despesas: _numero(json['despesas']),
        receitas: _numero(json['receitas']),
      );
}

class DadosPainel {
  const DadosPainel({
    required this.nomeUsuario,
    required this.resumo,
    required this.saldoAnterior,
    required this.despesasPorCategoria,
    required this.orcamentos,
    required this.tendencia,
    required this.recentes,
    this.orcamentoTotal,
    this.gastosPorPessoa = const [],
    this.saldoDiario = const [],
    this.cartoes = const [],
  });

  final String nomeUsuario;
  final Resumo resumo;
  final double saldoAnterior;
  final List<CategoriaTotal> despesasPorCategoria;
  final List<Orcamento> orcamentos;
  final List<PontoTendencia> tendencia;
  final List<Transacao> recentes;
  final TotalOrcamentos? orcamentoTotal;
  final List<GastoPessoa> gastosPorPessoa;

  /// Saldo acumulado dia a dia (indice 0 = dia 1).
  final List<double> saldoDiario;

  /// Cartoes ativos com a fatura de hoje (nao depende do mes).
  final List<ResumoCartao> cartoes;

  factory DadosPainel.fromJson(Map<String, dynamic> json) => DadosPainel(
        nomeUsuario: (json['usuario'] as Map<String, dynamic>?)?['nome'] as String? ?? '',
        resumo: Resumo.fromJson(json['resumo'] as Map<String, dynamic>),
        saldoAnterior: _numero(json['saldoAnterior']),
        despesasPorCategoria: _lista(json['despesasPorCategoria'], CategoriaTotal.fromJson),
        orcamentos: _lista(json['orcamentos'], Orcamento.fromJson),
        tendencia: _lista(json['tendencia'], PontoTendencia.fromJson),
        recentes: _lista(json['recentes'], Transacao.fromJson),
        orcamentoTotal: json['orcamentoTotal'] is Map<String, dynamic>
            ? TotalOrcamentos.fromJson(json['orcamentoTotal'] as Map<String, dynamic>)
            : null,
        gastosPorPessoa: _lista(json['gastosPorPessoa'], GastoPessoa.fromJson),
        saldoDiario: (json['saldoDiario'] as List?)?.map(_numero).toList() ?? const [],
        cartoes: _lista(json['cartoes'], ResumoCartao.fromJson),
      );
}

List<T> _lista<T>(Object? valor, T Function(Map<String, dynamic>) converter) =>
    valor is List ? valor.map((e) => converter(e as Map<String, dynamic>)).toList() : <T>[];
