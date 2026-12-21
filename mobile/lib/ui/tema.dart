import 'package:material_ui/material_ui.dart';

/// Paletas do site (src/lib/paletas.ts + globals.css). Lavanda e a padrao;
/// os hex da Lavanda sao os oklch do globals.css convertidos pra sRGB.
enum Paleta {
  lavanda('Lavanda', 'Lilás, a identidade original'),
  champanhe('Champanhe', 'Grafite com dourado suave'),
  oceano('Oceano', 'Azul-marinho e azul-céu'),
  salvia('Sálvia', 'Verde-acinzentado e areia');

  const Paleta(this.nome, this.descricao);

  final String nome;
  final String descricao;

  static Paleta de(String? id) => Paleta.values.firstWhere((p) => p.name == id, orElse: () => Paleta.lavanda);
}

/// Tokens de cor do app -- os mesmos nomes do CSS do site, em portugues.
@immutable
class CoresApp extends ThemeExtension<CoresApp> {
  const CoresApp({
    required this.fundo,
    required this.texto,
    required this.card,
    required this.popover,
    required this.primaria,
    required this.primaria2,
    required this.textoPrimaria,
    required this.mudo,
    required this.textoMudo,
    required this.destaque,
    required this.borda,
    required this.perigo,
    required this.receita,
    required this.despesa,
    required this.alerta,
    required this.escuro,
  });

  final Color fundo;
  final Color texto;
  final Color card;
  final Color popover;
  final Color primaria;

  /// Parceira da primaria nos degrades (logo, item ativo, avatar).
  final Color primaria2;

  /// Texto em cima da primaria.
  final Color textoPrimaria;
  final Color mudo;
  final Color textoMudo;
  final Color destaque;
  final Color borda;
  final Color perigo;
  final Color receita;
  final Color despesa;
  final Color alerta;
  final bool escuro;

  /// Degrade da identidade (botao principal, item ativo, avatar).
  LinearGradient get degrade => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [primaria, primaria2],
      );

  /// Sombra colorida na cor da paleta (nunca preto chapado), como no site.
  List<BoxShadow> brilho([double forca = 1]) => [
        BoxShadow(
          color: primaria.withValues(alpha: (escuro ? 0.45 : 0.35) * forca),
          blurRadius: 24,
          spreadRadius: -8,
          offset: const Offset(0, 10),
        ),
      ];

  List<BoxShadow> get sombraCard => escuro
      ? const [BoxShadow(color: Color(0xCC000000), blurRadius: 36, spreadRadius: -18, offset: Offset(0, 16))]
      : [BoxShadow(color: texto.withValues(alpha: 0.12), blurRadius: 24, spreadRadius: -10, offset: const Offset(0, 8))];

  @override
  CoresApp copyWith() => this;

  @override
  CoresApp lerp(CoresApp? outro, double t) {
    if (outro == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return CoresApp(
      fundo: l(fundo, outro.fundo),
      texto: l(texto, outro.texto),
      card: l(card, outro.card),
      popover: l(popover, outro.popover),
      primaria: l(primaria, outro.primaria),
      primaria2: l(primaria2, outro.primaria2),
      textoPrimaria: l(textoPrimaria, outro.textoPrimaria),
      mudo: l(mudo, outro.mudo),
      textoMudo: l(textoMudo, outro.textoMudo),
      destaque: l(destaque, outro.destaque),
      borda: l(borda, outro.borda),
      perigo: l(perigo, outro.perigo),
      receita: l(receita, outro.receita),
      despesa: l(despesa, outro.despesa),
      alerta: l(alerta, outro.alerta),
      escuro: t < 0.5 ? escuro : outro.escuro,
    );
  }
}

extension CoresDoContexto on BuildContext {
  CoresApp get cores => Theme.of(this).extension<CoresApp>()!;
}

CoresApp _cores(Paleta paleta, bool escuro) {
  const receitaClaro = Color(0xFF168F65);
  const receitaEscuro = Color(0xFF3DD39A);
  const despesaClaro = Color(0xFFD8151E);
  const alertaClaro = Color(0xFFC98500);
  const alertaEscuro = Color(0xFFEDA100);

  CoresApp c({
    required int fundo,
    required int texto,
    required int card,
    required int popover,
    required int primaria,
    required int primaria2,
    required int textoPrimaria,
    required int mudo,
    required int textoMudo,
    required int destaque,
    required Color borda,
    required int perigo,
  }) =>
      CoresApp(
        fundo: Color(fundo),
        texto: Color(texto),
        card: Color(card),
        popover: Color(popover),
        primaria: Color(primaria),
        primaria2: Color(primaria2),
        textoPrimaria: Color(textoPrimaria),
        mudo: Color(mudo),
        textoMudo: Color(textoMudo),
        destaque: Color(destaque),
        borda: borda,
        perigo: Color(perigo),
        receita: escuro ? receitaEscuro : receitaClaro,
        despesa: escuro ? Color(perigo) : despesaClaro,
        alerta: escuro ? alertaEscuro : alertaClaro,
        escuro: escuro,
      );

  final bordaEscura = Colors.white.withValues(alpha: 0.10);

  return switch ((paleta, escuro)) {
    (Paleta.lavanda, true) => c(
        fundo: 0xFF080910, texto: 0xFFF5F5F8, card: 0xFF1C1C2B, popover: 0xFF1C1C2B,
        primaria: 0xFFC0B4FE, primaria2: 0xFF7BA4F0, textoPrimaria: 0xFF10101C,
        mudo: 0xFF202026, textoMudo: 0xFF9292A0, destaque: 0xFF2B2740, borda: bordaEscura, perigo: 0xFFFF6467),
    (Paleta.lavanda, false) => c(
        fundo: 0xFFE9E8F1, texto: 0xFF181624, card: 0xFFF4F4F8, popover: 0xFFF7F7FA,
        primaria: 0xFF7549D2, primaria2: 0xFF4376D8, textoPrimaria: 0xFFFAF9FD,
        mudo: 0xFFE3E3EC, textoMudo: 0xFF5A5968, destaque: 0xFFDEDAF4, borda: const Color(0xFFD5D4DF), perigo: 0xFFD8151E),
    (Paleta.champanhe, true) => c(
        fundo: 0xFF0D0D0E, texto: 0xFFF4F1EA, card: 0xFF17171A, popover: 0xFF1C1C1F,
        primaria: 0xFFE0C48F, primaria2: 0xFFB38A4C, textoPrimaria: 0xFF1F170A,
        mudo: 0xFF1F1F22, textoMudo: 0xFFAAA395, destaque: 0xFF2B2620,
        borda: const Color(0xFFFFF0D7).withValues(alpha: 0.08), perigo: 0xFFF08E7C),
    (Paleta.champanhe, false) => c(
        fundo: 0xFFE9E6DF, texto: 0xFF221F19, card: 0xFFF5F3EE, popover: 0xFFF8F6F2,
        primaria: 0xFF8B6A2B, primaria2: 0xFFB58F4C, textoPrimaria: 0xFFFFFFFF,
        mudo: 0xFFE4E0D7, textoMudo: 0xFF68614F, destaque: 0xFFE9DEC8, borda: const Color(0xFFD8D2C5), perigo: 0xFFB44A3C),
    (Paleta.oceano, true) => c(
        fundo: 0xFF070E1B, texto: 0xFFEEF4FF, card: 0xFF0F1829, popover: 0xFF131D31,
        primaria: 0xFF7EC8FF, primaria2: 0xFF6F86FF, textoPrimaria: 0xFF052038,
        mudo: 0xFF142036, textoMudo: 0xFF93A5C2, destaque: 0xFF16294A,
        borda: const Color(0xFFA0C8FF).withValues(alpha: 0.08), perigo: 0xFFFF8484),
    (Paleta.oceano, false) => c(
        fundo: 0xFFE2E8F1, texto: 0xFF131E35, card: 0xFFF1F4F9, popover: 0xFFF5F7FB,
        primaria: 0xFF2C62C6, primaria2: 0xFF1797B3, textoPrimaria: 0xFFFFFFFF,
        mudo: 0xFFDDE4EE, textoMudo: 0xFF53617E, destaque: 0xFFD6E2F5, borda: const Color(0xFFCDD6E3), perigo: 0xFFC2433E),
    (Paleta.salvia, true) => c(
        fundo: 0xFF0B0F0D, texto: 0xFFEEF3EF, card: 0xFF141A17, popover: 0xFF18201C,
        primaria: 0xFFB4D6BD, primaria2: 0xFFD8C896, textoPrimaria: 0xFF11251A,
        mudo: 0xFF19211D, textoMudo: 0xFFA0AEA6, destaque: 0xFF1D2A22,
        borda: const Color(0xFFD7F5E1).withValues(alpha: 0.075), perigo: 0xFFF39282),
    (Paleta.salvia, false) => c(
        fundo: 0xFFE3E8E2, texto: 0xFF18221C, card: 0xFFF1F4EF, popover: 0xFFF5F7F3,
        primaria: 0xFF3D6E53, primaria2: 0xFF8C7A45, textoPrimaria: 0xFFFFFFFF,
        mudo: 0xFFDDE3DB, textoMudo: 0xFF56665C, destaque: 0xFFD5E3D6, borda: const Color(0xFFCFD7CD), perigo: 0xFFB9483C),
  };
}

/// `--dart-define=PLATAFORMA=ios` faz o app se comportar como no iPhone
/// (rolagem elastica, transicoes, gestos) mesmo rodando no navegador -- usado
/// pela previa de iPhone (tool/previa_iphone). Sem isso, segue o aparelho.
final TargetPlatform? _plataformaForcada = switch (const String.fromEnvironment('PLATAFORMA')) {
  'ios' => TargetPlatform.iOS,
  'android' => TargetPlatform.android,
  _ => null,
};

const fonteApp = 'Geist';

ThemeData criarTema(Paleta paleta, Brightness brilho) {
  final escuro = brilho == Brightness.dark;
  final c = _cores(paleta, escuro);

  final esquema = ColorScheme(
    brightness: brilho,
    primary: c.primaria,
    onPrimary: c.textoPrimaria,
    primaryContainer: c.destaque,
    onPrimaryContainer: c.texto,
    secondary: c.primaria2,
    onSecondary: c.textoPrimaria,
    tertiary: c.primaria2,
    onTertiary: c.textoPrimaria,
    error: c.perigo,
    onError: escuro ? c.fundo : Colors.white,
    surface: c.fundo,
    onSurface: c.texto,
    onSurfaceVariant: c.textoMudo,
    surfaceContainerLowest: c.fundo,
    surfaceContainerLow: c.card,
    surfaceContainer: c.card,
    surfaceContainerHigh: c.popover,
    surfaceContainerHighest: c.mudo,
    outline: c.textoMudo.withValues(alpha: 0.5),
    outlineVariant: c.borda,
    inverseSurface: c.texto,
    onInverseSurface: c.fundo,
    surfaceTint: Colors.transparent,
  );

  final base = ThemeData(
    brightness: brilho,
    platform: _plataformaForcada,
    colorScheme: esquema,
    useMaterial3: true,
    fontFamily: fonteApp,
    scaffoldBackgroundColor: c.fundo,
    extensions: [c],
  );

  final texto = base.textTheme.apply(fontFamily: fonteApp, bodyColor: c.texto, displayColor: c.texto);
  final raio = BorderRadius.circular(16);

  return base.copyWith(
    textTheme: texto.copyWith(
      headlineLarge: texto.headlineLarge?.copyWith(fontWeight: FontWeight.w600, letterSpacing: -1),
      headlineMedium: texto.headlineMedium?.copyWith(fontWeight: FontWeight.w600, letterSpacing: -0.8),
      headlineSmall: texto.headlineSmall?.copyWith(fontWeight: FontWeight.w600, letterSpacing: -0.5),
      titleLarge: texto.titleLarge?.copyWith(fontWeight: FontWeight.w600, letterSpacing: -0.4),
      titleMedium: texto.titleMedium?.copyWith(fontWeight: FontWeight.w600, letterSpacing: -0.2),
      titleSmall: texto.titleSmall?.copyWith(fontWeight: FontWeight.w600),
      labelSmall: texto.labelSmall?.copyWith(letterSpacing: 0.2),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      foregroundColor: c.texto,
      titleTextStyle: texto.titleLarge?.copyWith(fontWeight: FontWeight.w600, letterSpacing: -0.4),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: escuro ? Colors.white.withValues(alpha: 0.045) : c.mudo.withValues(alpha: 0.7),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(borderRadius: raio, borderSide: BorderSide(color: c.borda)),
      enabledBorder: OutlineInputBorder(borderRadius: raio, borderSide: BorderSide(color: c.borda)),
      focusedBorder: OutlineInputBorder(borderRadius: raio, borderSide: BorderSide(color: c.primaria, width: 1.5)),
      errorBorder: OutlineInputBorder(borderRadius: raio, borderSide: BorderSide(color: c.perigo)),
      focusedErrorBorder: OutlineInputBorder(borderRadius: raio, borderSide: BorderSide(color: c.perigo, width: 1.5)),
      labelStyle: TextStyle(color: c.textoMudo),
      hintStyle: TextStyle(color: c.textoMudo.withValues(alpha: 0.8)),
      prefixIconColor: c.textoMudo,
      suffixIconColor: c.textoMudo,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 52),
        shape: RoundedRectangleBorder(borderRadius: raio),
        textStyle: const TextStyle(fontFamily: fonteApp, fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        foregroundColor: c.texto,
        side: BorderSide(color: c.borda),
        shape: RoundedRectangleBorder(borderRadius: raio),
        textStyle: const TextStyle(fontFamily: fonteApp, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.primaria,
        textStyle: const TextStyle(fontFamily: fonteApp, fontWeight: FontWeight.w600),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        side: BorderSide(color: c.borda),
        selectedBackgroundColor: c.primaria,
        selectedForegroundColor: c.textoPrimaria,
        shape: RoundedRectangleBorder(borderRadius: raio),
      ),
    ),
    chipTheme: ChipThemeData(
      side: BorderSide(color: c.borda),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      backgroundColor: Colors.transparent,
      selectedColor: c.primaria.withValues(alpha: 0.18),
      labelStyle: TextStyle(fontFamily: fonteApp, color: c.texto, fontWeight: FontWeight.w500),
    ),
    dividerTheme: DividerThemeData(color: c.borda, thickness: 1, space: 1),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.popover,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: c.textoMudo.withValues(alpha: 0.4),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.popover,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: c.popover,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: c.borda)),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? c.textoPrimaria : c.textoMudo),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? c.primaria : c.mudo),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: c.primaria, linearTrackColor: c.mudo),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.popover,
      contentTextStyle: TextStyle(fontFamily: fonteApp, color: c.texto),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: FadeForwardsPageTransitionsBuilder(),
      },
    ),
  );
}
