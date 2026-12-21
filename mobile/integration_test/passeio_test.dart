// Passeio pelo app num aparelho de verdade, pra caçar bug visual.
//
//   flutter test integration_test/passeio_test.dart -d <aparelho> \
//     --dart-define=API_URL=http://localhost:3000 --dart-define=TOKEN_TESTE=<jwt>
//
// A cada tela imprime "SHOT:<nome>" e espera uns segundos parado, pra quem
// estiver lendo a saída tirar um screencap. Erros de layout/exceções saem como
// "ERRO_FLUTTER:" sem interromper o passeio.

import 'dart:convert';

import 'package:financ/main.dart' as app;
import 'package:financ/widgets/cartao_credito.dart';
import 'package:financ/widgets/comuns.dart';
import 'package:financ/widgets/navegacao.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

const _token = String.fromEnvironment('TOKEN_TESTE');

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('passeio', (tester) async {
    final onErrorOriginal = FlutterError.onError;
    FlutterError.onError = (d) {
      // ignore: avoid_print
      print('ERRO_FLUTTER: ${d.exceptionAsString().split('\n').first}');
      FlutterError.dumpErrorToConsole(d);
    };

    if (_token.isNotEmpty) {
      const s = FlutterSecureStorage();
      await s.write(key: 'token', value: _token);
      await s.write(key: 'expiraEm', value: DateTime.now().add(const Duration(hours: 20)).toIso8601String());
      await s.write(
          key: 'usuario',
          value: jsonEncode({'id': 'cmxw7yqz4000c4cuamw1b6z0k', 'nome': 'teste', 'email': 'teste@teste.com'}));
    }

    Future<void> esperar(int ms) async {
      final fim = DateTime.now().add(Duration(milliseconds: ms));
      while (DateTime.now().isBefore(fim)) {
        await Future<void>.delayed(const Duration(milliseconds: 40));
        await tester.pump();
      }
    }

    Future<void> foto(String nome) async {
      await esperar(1300);
      // ignore: avoid_print
      print('SHOT:$nome');
      await esperar(2600);
    }

    Future<void> passo(String nome, Future<void> Function() f) async {
      try {
        await f();
      } catch (e) {
        // ignore: avoid_print
        print('FALHA_PASSO: $nome: ${e.toString().split('\n').first}');
      }
    }

    final tamanho = tester.view.physicalSize / tester.view.devicePixelRatio;

    Future<void> rolar([double fracao = 0.45]) async {
      await tester.dragFrom(Offset(tamanho.width / 2, tamanho.height * 0.72), Offset(0, -tamanho.height * fracao));
      await esperar(700);
    }

    Future<void> voltar() async {
      await tester.binding.handlePopRoute();
      await esperar(900);
    }

    Future<void> aba(String rotulo) async {
      await tester.tap(find.descendant(of: find.byType(BarraNavegacao), matching: find.text(rotulo)));
      await esperar(900);
    }

    Future<void> tocarTexto(String texto) async {
      await tester.tap(find.text(texto).hitTestable().first);
      await esperar(900);
    }

    app.main();
    await esperar(4000);
    await foto('01-inicio');
    await passo('rolar inicio', () async {
      await rolar();
      await foto('02-inicio-rolado');
      await rolar(0.6);
      await foto('03-inicio-fim');
    });

    await passo('carteira', () async {
      await tester.dragFrom(Offset(tamanho.width / 2, tamanho.height * 0.3), Offset(0, tamanho.height * 0.9));
      await esperar(800);
      final carteira = find.byType(Carteira);
      if (carteira.evaluate().isNotEmpty) {
        await tester.ensureVisible(carteira);
        await esperar(600);
        await foto('04-carteira');
        await tester.tap(find.descendant(of: carteira, matching: find.byType(CartaoCredito)).last);
        await esperar(1200);
        await foto('05-carteira-toque');
      }
    });

    await passo('form despesa', () async {
      await tester.dragFrom(Offset(tamanho.width / 2, tamanho.height * 0.3), Offset(0, tamanho.height * 0.9));
      await esperar(800);
      await tocarTexto('Despesa');
      await foto('06-form-despesa');
      await tester.enterText(find.byType(TextField).first, '123,45');
      await esperar(600);
      await foto('07-form-valor');
      FocusManager.instance.primaryFocus?.unfocus();
      await esperar(600);
      await rolar();
      await foto('08-form-rolado');
      await voltar();
    });

    await passo('extrato', () async {
      await aba('Extrato');
      await foto('10-extrato');
      await rolar();
      await foto('11-extrato-rolado');
      await tester.tap(find.byType(TransacaoTile).hitTestable().first);
      await esperar(1200);
      await foto('12-editar-transacao');
      await voltar();
    });

    await passo('cartoes', () async {
      await aba('Cartões');
      await foto('20-cartoes');
      await rolar();
      await foto('21-cartoes-rolado');
      await tester.fling(find.byType(PageView), const Offset(-300, 0), 1200);
      await esperar(1200);
      await foto('21b-cartoes-carrossel');
      await tocarTexto('Ver fatura e lançamentos');
      await esperar(1200);
      await foto('22-cartao-detalhe');
      await rolar();
      await foto('23-cartao-detalhe-rolado');
      await voltar();
    });

    await passo('analises', () async {
      await aba('Análises');
      await foto('30-analises');
      await rolar();
      await foto('31-analises-rolado');
    });

    await passo('mais', () async {
      await aba('Mais');
      await foto('40-mais');
      const itens = {
        'Orçamentos': 'Novo orçamento',
        'Categorias': 'Nova categoria',
        'Recorrentes': 'Novo recorrente',
        'WhatsApp': null,
        'Household': null,
      };
      var i = 0;
      for (final MapEntry(key: item, value: botao) in itens.entries) {
        i++;
        await passo('mais/$item', () async {
          await tocarTexto(item);
          await esperar(1000);
          await foto('4$i-$item');
          if (botao != null) {
            await tocarTexto(botao);
            await esperar(900);
            await foto('4$i-$item-folha');
            await voltar();
          }
          await voltar();
        });
      }
      await rolar();
      await foto('47-mais-rolado');
      await tocarTexto('Claro');
      await esperar(800);
      await foto('48-mais-claro');
      await aba('Início');
      await foto('49-inicio-claro');
      await aba('Mais');
      await tocarTexto('Escuro');
      await esperar(600);
    });

    await passo('cartao novo', () async {
      await aba('Cartões');
      await tester.tap(find.byIcon(Icons.add_card_rounded));
      await esperar(1000);
      await foto('24-cartao-novo');
      await voltar();
    });

    await passo('no cartao', () async {
      await aba('Início');
      await tocarTexto('No cartão');
      await esperar(1000);
      await foto('09-form-no-cartao');
      await tocarTexto('Receita');
      await esperar(700);
      await foto('09-form-receita');
      await voltar();
    });

    await passo('busca', () async {
      await tester.tap(find.byTooltip('Buscar').first);
      await esperar(800);
      await tester.enterText(find.byType(TextField).first, 'mercado');
      await esperar(2000);
      await foto('50-busca');
      FocusManager.instance.primaryFocus?.unfocus();
      await esperar(500);
      await voltar();
    });

    await passo('novo pelo +', () async {
      await tester.tap(find.bySemanticsLabel('Novo lançamento'));
      await esperar(1000);
      await foto('60-form-mais');
      await voltar();
    });

    FlutterError.onError = onErrorOriginal;
  });
}
