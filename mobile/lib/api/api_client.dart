import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../ui/formatos.dart';
import 'models.dart';

class ApiException implements Exception {
  const ApiException(this.mensagem, {this.status});

  final String mensagem;
  final int? status;

  @override
  String toString() => mensagem;
}

/// Token ausente, expirado ou invalido -- o app volta pra tela de login.
class NaoAutenticadoException extends ApiException {
  const NaoAutenticadoException() : super('Sua sessão expirou. Entre de novo.', status: 401);
}

/// Cliente da API do Next.js. Autentica com `Authorization: Bearer <token>`
/// (o mesmo JWT que o site guarda no cookie).
class ApiClient {
  ApiClient({required this.baseUrl, http.Client? client}) : _client = client ?? http.Client();

  final String baseUrl;
  final http.Client _client;

  String? _token;

  /// Chamado quando o servidor recusa o token (401) -- ver main.dart.
  void Function()? onNaoAutenticado;

  List<Categoria>? _categorias;

  String? get token => _token;

  set token(String? valor) {
    _token = valor;
    // Outra conta pode ser de outro household.
    _categorias = null;
  }

  // ---------------------------------------------------------------- auth

  Future<({String token, DateTime expiraEm, Usuario usuario})> login(String email, String senha) async {
    final json = await _enviar('POST', '/api/mobile/login', corpo: {'email': email, 'password': senha}, autenticado: false)
        as Map<String, dynamic>;
    return (
      token: json['token'] as String,
      expiraEm: DateTime.parse(json['expiraEm'] as String),
      usuario: Usuario.fromJson(json['usuario'] as Map<String, dynamic>),
    );
  }

  // ------------------------------------------------------------- leitura

  Future<Painel> painel(DateTime mes) async {
    final json = await _enviar('GET', '/api/mobile/dashboard', query: {'mes': mesParam(mes)});
    return Painel.fromJson(json as Map<String, dynamic>);
  }

  Future<List<Transacao>> transacoes(DateTime mes, {String? busca}) async {
    final json = await _enviar('GET', '/api/mobile/transacoes', query: {'mes': mesParam(mes), 'q': busca});
    return (json as List).map((e) => Transacao.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// Fica em memoria ate o logout -- categoria muda pouco e e usada em toda tela.
  Future<List<Categoria>> categorias({bool recarregar = false}) async {
    if (!recarregar && _categorias != null) return _categorias!;
    final json = await _enviar('GET', '/api/mobile/categorias');
    return _categorias = (json as List).map((e) => Categoria.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<List<Cartao>> cartoes() async {
    final json = await _enviar('GET', '/api/mobile/cartoes');
    return (json as List).map((e) => Cartao.fromJson(e as Map<String, dynamic>)).toList();
  }

  // ------------------------------------------------------------- escrita

  /// [data] e a data da COMPRA -- no cartao, o servidor calcula a fatura de cada parcela.
  /// Devolve quantas parcelas foram criadas.
  Future<int> criarTransacao({
    required Tipo tipo,
    required double valor,
    required String categoria,
    required String? descricao,
    required DateTime data,
    String? cartaoId,
    int parcelas = 1,
  }) async {
    final json = await _enviar('POST', '/api/transactions', corpo: {
      'tipo': tipo.name,
      'valor': valor,
      'categoria': categoria,
      'descricao': descricao,
      'data': dataApi(data),
      'cartaoId': cartaoId,
      'parcelas': parcelas,
    }) as Map<String, dynamic>;
    return json['parcelas'] as int? ?? 1;
  }

  /// [todasAsParcelas]: descricao e categoria valem pra compra inteira (o valor so pra esta parcela).
  Future<void> editarTransacao(
    String id, {
    required Tipo tipo,
    required double valor,
    required String categoria,
    required String? descricao,
    DateTime? data,
    bool todasAsParcelas = false,
  }) async {
    await _enviar(
      'PATCH',
      '/api/transactions/$id',
      query: {'escopo': todasAsParcelas ? 'todas' : null},
      corpo: {
        'tipo': tipo.name,
        'valor': valor,
        'categoria': categoria,
        'descricao': descricao,
        if (data != null) 'data': dataApi(data),
      },
    );
  }

  Future<void> excluirTransacao(String id, {bool todasAsParcelas = false}) async {
    await _enviar('DELETE', '/api/transactions/$id', query: {'escopo': todasAsParcelas ? 'todas' : null});
  }

  // ---------------------------------------------------------------- http

  Future<Object?> _enviar(
    String metodo,
    String caminho, {
    Map<String, String?>? query,
    Object? corpo,
    bool autenticado = true,
  }) async {
    final parametros = <String, String>{
      for (final entrada in (query ?? const <String, String?>{}).entries)
        if (entrada.value != null && entrada.value!.isNotEmpty) entrada.key: entrada.value!,
    };
    final uri = Uri.parse('$baseUrl$caminho').replace(queryParameters: parametros.isEmpty ? null : parametros);

    final requisicao = http.Request(metodo, uri)
      ..headers['Accept'] = 'application/json'
      ..followRedirects = false;
    if (autenticado && _token != null) requisicao.headers['Authorization'] = 'Bearer $_token';
    if (corpo != null) {
      requisicao.headers['Content-Type'] = 'application/json';
      requisicao.body = jsonEncode(corpo);
    }

    final http.Response resposta;
    try {
      resposta = await _client.send(requisicao).then(http.Response.fromStream).timeout(const Duration(seconds: 25));
    } on TimeoutException {
      throw const ApiException('O servidor demorou para responder. Tente de novo.');
    } on Exception {
      // ClientException, SocketException, HandshakeException...
      throw const ApiException('Sem conexão com o servidor.');
    }

    // O Next nem sempre manda charset no Content-Type, e o pacote http
    // assume latin1 nesse caso -- decodifica como UTF-8 na mao.
    Object? json;
    if (resposta.bodyBytes.isNotEmpty) {
      try {
        json = jsonDecode(utf8.decode(resposta.bodyBytes));
      } on FormatException {
        json = null;
      }
    }

    if (resposta.statusCode == 401 && autenticado) {
      onNaoAutenticado?.call();
      throw const NaoAutenticadoException();
    }
    if (resposta.statusCode < 200 || resposta.statusCode >= 300) {
      final mensagem = json is Map && json['error'] is String
          ? json['error'] as String
          : 'Erro inesperado no servidor (${resposta.statusCode}).';
      throw ApiException(mensagem, status: resposta.statusCode);
    }
    return json;
  }
}
