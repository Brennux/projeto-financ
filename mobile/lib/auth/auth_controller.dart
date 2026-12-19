import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../api/api_client.dart';
import '../api/models.dart';

/// Sessao do app: guarda o token no armazenamento seguro do sistema
/// (Keychain no iOS, Keystore no Android) e avisa a interface quando a
/// pessoa entra ou sai.
class AuthController extends ChangeNotifier {
  AuthController(this.api, {FlutterSecureStorage? armazenamento})
      : _armazenamento = armazenamento ?? const FlutterSecureStorage();

  final ApiClient api;
  final FlutterSecureStorage _armazenamento;

  static const _chaveToken = 'token';
  static const _chaveExpira = 'expiraEm';
  static const _chaveUsuario = 'usuario';

  Usuario? _usuario;

  Usuario? get usuario => _usuario;
  bool get logado => _usuario != null && api.token != null;

  /// Restaura a sessao salva (se ainda valida) na abertura do app.
  Future<void> carregar() async {
    try {
      final token = await _armazenamento.read(key: _chaveToken);
      final expira = DateTime.tryParse(await _armazenamento.read(key: _chaveExpira) ?? '');
      final usuario = await _armazenamento.read(key: _chaveUsuario);
      if (token == null || expira == null || usuario == null || expira.isBefore(DateTime.now())) {
        await _limpar();
        return;
      }
      api.token = token;
      _usuario = Usuario.fromJson(jsonDecode(usuario) as Map<String, dynamic>);
    } catch (_) {
      // Armazenamento corrompido (ex.: app reinstalado no iOS): comeca do zero.
      await _limpar();
    }
    notifyListeners();
  }

  /// Lanca [ApiException] com a mensagem do servidor se nao der certo.
  Future<void> entrar(String email, String senha) async {
    final sessao = await api.login(email.trim(), senha);
    api.token = sessao.token;
    _usuario = sessao.usuario;
    await _armazenamento.write(key: _chaveToken, value: sessao.token);
    await _armazenamento.write(key: _chaveExpira, value: sessao.expiraEm.toIso8601String());
    await _armazenamento.write(key: _chaveUsuario, value: jsonEncode(sessao.usuario.toJson()));
    notifyListeners();
  }

  Future<void> sair() async {
    if (!logado) return;
    await _limpar();
    notifyListeners();
  }

  Future<void> _limpar() async {
    api.token = null;
    _usuario = null;
    try {
      await _armazenamento.deleteAll();
    } catch (_) {
      // Nada a fazer: o token em memoria ja foi apagado.
    }
  }
}

/// Disponibiliza a sessao e o cliente da API pra arvore de widgets.
class AppScope extends InheritedNotifier<AuthController> {
  const AppScope({super.key, required AuthController auth, required super.child}) : super(notifier: auth);

  /// Reconstroi quem chamou quando a pessoa entra/sai.
  static AuthController auth(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// Pra usar fora do build (ex.: no onPressed), sem se inscrever em mudancas.
  static AuthController lerAuth(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// So le o cliente, sem se inscrever em mudancas.
  static ApiClient api(BuildContext context) => context.getInheritedWidgetOfExactType<AppScope>()!.notifier!.api;
}
