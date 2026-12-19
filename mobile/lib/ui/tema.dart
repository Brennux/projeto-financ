import 'package:material_ui/material_ui.dart';

/// Identidade "Lavanda" do site (a paleta padrao).
const _semente = Color(0xFF7E4AE6);

const corReceita = Color(0xFF1BAF7A);
const corDespesa = Color(0xFFE34948);

/// `--dart-define=PLATAFORMA=ios` faz o app se comportar como no iPhone
/// (rolagem elastica, transicoes, gestos) mesmo rodando no navegador -- usado
/// pela previa de iPhone (tool/previa_iphone). Sem isso, segue o aparelho.
final TargetPlatform? _plataformaForcada = switch (const String.fromEnvironment('PLATAFORMA')) {
  'ios' => TargetPlatform.iOS,
  'android' => TargetPlatform.android,
  _ => null,
};

ThemeData _tema(Brightness brilho) {
  final esquema = ColorScheme.fromSeed(
    seedColor: _semente,
    brightness: brilho,
    surface: brilho == Brightness.dark ? const Color(0xFF0B0A12) : null,
  );
  return ThemeData(
    platform: _plataformaForcada,
    colorScheme: esquema,
    useMaterial3: true,
    inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
  );
}

final temaClaro = _tema(Brightness.light);
final temaEscuro = _tema(Brightness.dark);
