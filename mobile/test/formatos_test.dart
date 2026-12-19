import 'package:financ/ui/formatos.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  group('lerValor', () {
    test('aceita formato brasileiro, com ou sem milhar', () {
      expect(lerValor('12,5'), 12.5);
      expect(lerValor('1.234,56'), 1234.56);
      expect(lerValor(r'R$ 30'), 30);
      expect(lerValor(' 7,99 '), 7.99);
    });

    test('aceita ponto como decimal quando nao parece milhar', () {
      expect(lerValor('12.50'), 12.5);
      expect(lerValor('1.234'), 1234);
    });

    test('recusa vazio, zero, negativo e texto', () {
      expect(lerValor(''), isNull);
      expect(lerValor('0'), isNull);
      expect(lerValor('0,00'), isNull);
      expect(lerValor('-5'), isNull);
      expect(lerValor('abc'), isNull);
    });
  });

  test('moeda formata em real', () {
    expect(moeda(1234.5), r'R$ 1.234,50');
    expect(moeda(0), r'R$ 0,00');
  });

  test('parametros da API', () {
    expect(mesParam(DateTime(2026, 3)), '2026-03');
    expect(dataApi(DateTime(2026, 12, 5)), '2026-12-05');
  });

  test('textos por extenso', () {
    expect(mesPorExtenso(DateTime(2026, 12)), 'Dezembro de 2026');
    expect(dataCurta(DateTime(2026, 1, 9)), '09/01/2026');
  });

  test('valorParaCampo usa virgula e duas casas', () {
    expect(valorParaCampo(1234.5), '1234,50');
    expect(lerValor(valorParaCampo(1234.5)), 1234.5);
  });
}
