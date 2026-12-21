import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'api/api_client.dart';
import 'auth/auth_controller.dart';
import 'config.dart';
import 'telas/inicio_tela.dart';
import 'telas/login_tela.dart';
import 'ui/preferencias.dart';
import 'ui/tema.dart';
import 'widgets/visual.dart';

final _navegador = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('pt_BR');
  Intl.defaultLocale = 'pt_BR';

  final api = ApiClient(baseUrl: apiUrl);
  final auth = AuthController(api);
  final preferencias = await Preferencias.carregar();

  // Token expirou no meio do uso: fecha o que estiver aberto e volta pro login.
  api.onNaoAutenticado = () {
    if (!auth.logado) return;
    final navegador = _navegador.currentState;
    navegador?.popUntil((rota) => rota.isFirst);
    final contexto = _navegador.currentContext;
    if (contexto != null) avisar(contexto, 'Sua sessão expirou. Entre de novo.', tipo: TipoAviso.info);
    auth.sair();
  };

  await auth.carregar();
  runApp(FinancApp(auth: auth, preferencias: preferencias));
}

class FinancApp extends StatelessWidget {
  const FinancApp({super.key, required this.auth, required this.preferencias});

  final AuthController auth;
  final Preferencias preferencias;

  @override
  Widget build(BuildContext context) {
    return PreferenciasScope(
      preferencias: preferencias,
      child: AppScope(
        auth: auth,
        child: ListenableBuilder(
          listenable: preferencias,
          builder: (context, _) => MaterialApp(
            title: 'Financ',
            debugShowCheckedModeBanner: false,
            navigatorKey: _navegador,
            theme: criarTema(preferencias.paleta, Brightness.light),
            darkTheme: criarTema(preferencias.paleta, Brightness.dark),
            themeMode: preferencias.modo,
            themeAnimationDuration: const Duration(milliseconds: 450),
            locale: const Locale('pt', 'BR'),
            supportedLocales: const [Locale('pt', 'BR')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: const _Raiz(),
          ),
        ),
      ),
    );
  }
}

class _Raiz extends StatelessWidget {
  const _Raiz();

  @override
  Widget build(BuildContext context) {
    final logado = AppScope.auth(context).logado;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 500),
      switchInCurve: curvaSuave,
      transitionBuilder: (filho, a) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween(begin: 1.03, end: 1.0).animate(a), child: filho),
      ),
      child: logado ? const InicioTela(key: ValueKey('inicio')) : const LoginTela(key: ValueKey('login')),
    );
  }
}
