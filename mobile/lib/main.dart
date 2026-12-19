import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'api/api_client.dart';
import 'auth/auth_controller.dart';
import 'config.dart';
import 'telas/inicio_tela.dart';
import 'telas/login_tela.dart';
import 'ui/tema.dart';

final _navegador = GlobalKey<NavigatorState>();
final _mensagens = GlobalKey<ScaffoldMessengerState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('pt_BR');
  Intl.defaultLocale = 'pt_BR';

  final api = ApiClient(baseUrl: apiUrl);
  final auth = AuthController(api);

  // Token expirou no meio do uso: fecha o que estiver aberto e volta pro login.
  api.onNaoAutenticado = () {
    if (!auth.logado) return;
    _navegador.currentState?.popUntil((rota) => rota.isFirst);
    _mensagens.currentState?.showSnackBar(
      const SnackBar(content: Text('Sua sessão expirou. Entre de novo.')),
    );
    auth.sair();
  };

  await auth.carregar();
  runApp(FinancApp(auth: auth));
}

class FinancApp extends StatelessWidget {
  const FinancApp({super.key, required this.auth});

  final AuthController auth;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      auth: auth,
      child: MaterialApp(
        title: 'Financ',
        debugShowCheckedModeBanner: false,
        navigatorKey: _navegador,
        scaffoldMessengerKey: _mensagens,
        theme: temaClaro,
        darkTheme: temaEscuro,
        locale: const Locale('pt', 'BR'),
        supportedLocales: const [Locale('pt', 'BR')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const _Raiz(),
      ),
    );
  }
}

class _Raiz extends StatelessWidget {
  const _Raiz();

  @override
  Widget build(BuildContext context) {
    return AppScope.auth(context).logado ? const InicioTela() : const LoginTela();
  }
}
