import 'package:financ/api/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('dataDoServidor usa o dia em UTC (coluna @db.Date)', () {
    final data = dataDoServidor('2026-12-10T00:00:00.000Z');
    expect([data.year, data.month, data.day], [2026, 12, 10]);
  });

  test('Transacao le o formato de /api/mobile/transacoes', () {
    final t = Transacao.fromJson({
      'id': 't1',
      'tipo': 'despesa',
      'valor': 99.9,
      'categoria': 'Mercado',
      'descricao': null,
      'data': '2027-01-15T00:00:00.000Z',
      'origem': 'whatsapp',
      'autor': {'id': 'u1', 'nome': 'Ana Souza'},
      'cartao': {'id': 'c1', 'nome': 'Nubank', 'cor': 'violeta'},
      'dataCompra': '2026-12-10T00:00:00.000Z',
      'parcelamentoId': 'p1',
      'parcelaNumero': 1,
      'parcelaTotal': 3,
    });

    expect(t.tipo, Tipo.despesa);
    expect(t.titulo, 'Mercado');
    expect(t.autorNome, 'Ana Souza');
    expect(t.cartaoNome, 'Nubank');
    expect(t.dataCompra, DateTime(2026, 12, 10));
    expect(t.parcelada, isTrue);
    expect(t.dataEditavel, isFalse);
  });

  test('Painel tolera listas vazias e valores inteiros', () {
    final painel = DadosPainel.fromJson({
      'usuario': {'nome': 'Ana'},
      'resumo': {'receitas': 1000, 'despesas': 250.5, 'saldo': 749.5},
      'saldoAnterior': 0,
      'despesasPorCategoria': [],
      'orcamentos': [
        {'id': 'o1', 'categoria': 'Mercado', 'limite': 500, 'gasto': 450, 'percentual': 0.9, 'status': 'warning'},
      ],
      'tendencia': [],
      'recentes': [],
    });

    expect(painel.resumo.receitas, 1000.0);
    expect(painel.orcamentos.single.status, StatusOrcamento.warning);
    expect(painel.recentes, isEmpty);
  });
}
