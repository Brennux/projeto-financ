import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

import 'tema.dart';

/// Preferencias de aparencia, por aparelho (como a paleta do site, que fica
/// no localStorage).
class Preferencias extends ChangeNotifier {
  Preferencias._(this._prefs)
      : _paleta = Paleta.de(_prefs?.getString(_chavePaleta)),
        _modo = ThemeMode.values.firstWhere(
          (m) => m.name == _prefs?.getString(_chaveModo),
          orElse: () => ThemeMode.dark,
        ),
        _esconderValores = _prefs?.getBool(_chaveEsconder) ?? false;

  static const _chavePaleta = 'paleta';
  static const _chaveModo = 'modoTema';
  static const _chaveEsconder = 'esconderValores';

  final SharedPreferences? _prefs;

  static Future<Preferencias> carregar() async {
    try {
      return Preferencias._(await SharedPreferences.getInstance());
    } catch (_) {
      // Sem armazenamento: vale so enquanto o app estiver aberto.
      return Preferencias._(null);
    }
  }

  Paleta _paleta;
  ThemeMode _modo;
  bool _esconderValores;

  Paleta get paleta => _paleta;
  ThemeMode get modo => _modo;

  /// Olho do saldo: troca os valores por "•••" (pra abrir o app em publico).
  bool get esconderValores => _esconderValores;

  set paleta(Paleta valor) {
    if (valor == _paleta) return;
    _paleta = valor;
    _prefs?.setString(_chavePaleta, valor.name);
    notifyListeners();
  }

  set modo(ThemeMode valor) {
    if (valor == _modo) return;
    _modo = valor;
    _prefs?.setString(_chaveModo, valor.name);
    notifyListeners();
  }

  void alternarValores() {
    _esconderValores = !_esconderValores;
    _prefs?.setBool(_chaveEsconder, _esconderValores);
    notifyListeners();
  }
}

class PreferenciasScope extends InheritedNotifier<Preferencias> {
  const PreferenciasScope({super.key, required Preferencias preferencias, required super.child})
      : super(notifier: preferencias);

  /// Reconstroi quem chamou quando alguma preferencia muda.
  static Preferencias de(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PreferenciasScope>()!.notifier!;

  /// Pra usar em callbacks, sem se inscrever.
  static Preferencias ler(BuildContext context) =>
      context.getInheritedWidgetOfExactType<PreferenciasScope>()!.notifier!;
}
