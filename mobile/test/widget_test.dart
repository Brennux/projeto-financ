import 'package:financ/api/api_client.dart';
import 'package:financ/auth/auth_controller.dart';
import 'package:financ/main.dart';
import 'package:financ/ui/preferencias.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  testWidgets('sem sessao, abre na tela de login e valida os campos', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final preferencias = await Preferencias.carregar();
    final auth = AuthController(ApiClient(baseUrl: 'http://teste.invalid'));
    await tester.pumpWidget(FinancApp(auth: auth, preferencias: preferencias));
    // O fundo animado nunca "assenta": avanca o tempo das animacoes de entrada.
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Financ'), findsOneWidget);
    expect(find.text('Entrar'), findsOneWidget);

    // Enviar vazio mostra os erros de validacao e nao chama a API.
    await tester.tap(find.text('Entrar'));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Informe um email válido.'), findsOneWidget);
    expect(find.text('Informe sua senha.'), findsOneWidget);
  });
}
