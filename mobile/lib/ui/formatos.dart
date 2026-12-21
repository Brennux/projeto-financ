import 'dart:math' as math;

import 'package:intl/intl.dart';

final _moeda = NumberFormat.currency(locale: 'pt_BR', symbol: r'R$', decimalDigits: 2);

/// "R$ 1.234,56" (com espaco normal, nao o NBSP do intl).
String moeda(double valor) => _moeda.format(valor).replaceAll(' ', ' ');

final _inteiro = NumberFormat.decimalPattern('pt_BR');

/// Valor separado pra desenhar os centavos menores: (R$, "24.806", "17").
({String simbolo, String inteiro, String centavos}) moedaPartes(double valor) {
  final centavosTotais = (valor.abs() * 100).round();
  return (
    simbolo: r'R$',
    inteiro: _inteiro.format(centavosTotais ~/ 100),
    centavos: (centavosTotais % 100).toString().padLeft(2, '0'),
  );
}

/// "R$ 1,2 mil" -- eixos e rotulos curtos.
String moedaCompacta(double valor) {
  final abs = valor.abs();
  final sinal = valor < 0 ? '−' : '';
  if (abs >= 1000000) return '$sinal${r'R$'} ${(abs / 1000000).toStringAsFixed(1).replaceAll('.', ',')} mi';
  if (abs >= 1000) return '$sinal${r'R$'} ${(abs / 1000).toStringAsFixed(abs >= 10000 ? 0 : 1).replaceAll('.', ',')} mil';
  return '$sinal${r'R$'} ${abs.toStringAsFixed(0)}';
}

/// "Breno Nascimento" -> "BN"; "Breno" -> "BR".
String iniciais(String nome) {
  final partes = nome.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (partes.isEmpty) return '?';
  if (partes.length == 1) return partes.first.substring(0, math.min(2, partes.first.length)).toUpperCase();
  return '${partes.first[0]}${partes.last[0]}'.toUpperCase();
}

/// "Bom dia" / "Boa tarde" / "Boa noite" pela hora do aparelho.
String saudacao([DateTime? agora]) {
  final hora = (agora ?? DateTime.now()).hour;
  if (hora >= 5 && hora < 12) return 'Bom dia';
  if (hora >= 12 && hora < 18) return 'Boa tarde';
  return 'Boa noite';
}

/// "dez" / "Dez 2026" -- rotulos curtos de mes.
String mesCurto(DateTime mes, {bool comAno = false}) {
  final nome = _maiuscula(DateFormat('MMM', 'pt_BR').format(mes).replaceAll('.', ''));
  return comAno ? '$nome ${mes.year}' : nome;
}

/// "dezembro" (minusculo, sem ano) -- "Saldo de dezembro".
String mesPorExtensoCurto(DateTime mes) => DateFormat('MMMM', 'pt_BR').format(mes);

/// "10 dez".
String dataCurtaSemAno(DateTime data) => DateFormat("d MMM", 'pt_BR').format(data).replaceAll('.', '');

/// Dia com dois digitos: 3 -> "03".
String dia2(int dia) => _doisDigitos(dia);

String _doisDigitos(int n) => n.toString().padLeft(2, '0');

/// Parametro `?mes=` da API: "2026-12".
String mesParam(DateTime mes) => '${mes.year}-${_doisDigitos(mes.month)}';

/// Campo `data` da API: "2026-12-10".
String dataApi(DateTime data) => '${data.year}-${_doisDigitos(data.month)}-${_doisDigitos(data.day)}';

String _maiuscula(String texto) => texto.isEmpty ? texto : texto[0].toUpperCase() + texto.substring(1);

/// "Dezembro de 2026".
String mesPorExtenso(DateTime mes) => _maiuscula(DateFormat("MMMM 'de' y", 'pt_BR').format(mes));

/// "Quinta-feira, 10 de dezembro".
String diaPorExtenso(DateTime data) => _maiuscula(DateFormat("EEEE, d 'de' MMMM", 'pt_BR').format(data));

/// "10/12/2026".
String dataCurta(DateTime data) => DateFormat('dd/MM/yyyy', 'pt_BR').format(data);

String primeiroNome(String nome) {
  final partes = nome.trim().split(RegExp(r'\s+'));
  return partes.first;
}

/// Le o que a pessoa digitou no campo de valor: "1.234,56", "12,5", "12.50",
/// "R$ 30". Devolve null se nao for um valor positivo.
double? lerValor(String texto) {
  var limpo = texto.replaceAll(RegExp(r'[R$\s]'), '');
  if (limpo.isEmpty) return null;
  if (limpo.contains(',')) {
    // Formato brasileiro: ponto e milhar, virgula e decimal.
    limpo = limpo.replaceAll('.', '').replaceAll(',', '.');
  } else if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(limpo)) {
    // "1.234" ou "1.234.567": pontos de milhar.
    limpo = limpo.replaceAll('.', '');
  }
  final valor = double.tryParse(limpo);
  if (valor == null || valor <= 0 || valor.isNaN || valor.isInfinite) return null;
  return (valor * 100).roundToDouble() / 100;
}

/// Valor pra preencher o campo na edicao: "1234,5" -> "1234,50".
String valorParaCampo(double valor) => valor.toStringAsFixed(2).replaceAll('.', ',');
