import 'package:financ/api/api_client.dart';
import 'package:financ/auth/auth_controller.dart';
import 'package:financ/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  testWidgets('sem sessao, abre na tela de login e valida os campos', (tester) async {
    final auth = AuthController(ApiClient(baseUrl: 'http://teste.invalid'));
    await tester.pumpWidget(FinancApp(auth: auth));

    expect(find.text('Financ'), findsOneWidget);
    expect(find.text('Entrar'), findsOneWidget);

    // Enviar vazio mostra os erros de validacao e nao chama a API.
    await tester.tap(find.text('Entrar'));
    await tester.pump();

    expect(find.text('Informe um email válido.'), findsOneWidget);
    expect(find.text('Informe sua senha.'), findsOneWidget);
  });
}
