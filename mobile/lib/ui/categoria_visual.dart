import 'package:material_ui/material_ui.dart';

/// Mesma paleta fixa do site (src/lib/categorias/cores.ts): categorias e
/// cartoes guardam a CHAVE, nunca um hex.
const Map<String, ({Color claro, Color escuro})> _cores = {
  'azul': (claro: Color(0xFF2A78D6), escuro: Color(0xFF3987E5)),
  'laranja': (claro: Color(0xFFEB6834), escuro: Color(0xFFD95926)),
  'agua': (claro: Color(0xFF1BAF7A), escuro: Color(0xFF199E70)),
  'amarelo': (claro: Color(0xFFEDA100), escuro: Color(0xFFC98500)),
  'magenta': (claro: Color(0xFFE87BA4), escuro: Color(0xFFD55181)),
  'verde': (claro: Color(0xFF008300), escuro: Color(0xFF0CA30C)),
  'violeta': (claro: Color(0xFF6250D6), escuro: Color(0xFF9085E9)),
  'vermelho': (claro: Color(0xFFE34948), escuro: Color(0xFFE66767)),
  'cinza': (claro: Color(0xFF898781), escuro: Color(0xFF898781)),
};

Color corDaChave(String? chave, Brightness brilho) {
  final cor = _cores[chave] ?? _cores['cinza']!;
  return brilho == Brightness.dark ? cor.escuro : cor.claro;
}

/// Equivalentes Material dos icones lucide do site (src/lib/categorias/icones.ts).
const Map<String, IconData> _icones = {
  'carrinho': Icons.shopping_cart_outlined,
  'talheres': Icons.restaurant,
  'carro': Icons.directions_car_outlined,
  'combustivel': Icons.local_gas_station_outlined,
  'casa': Icons.home_outlined,
  'energia': Icons.bolt,
  'saude': Icons.monitor_heart_outlined,
  'carteira': Icons.account_balance_wallet_outlined,
  'trabalho': Icons.work_outline,
  'investimento': Icons.trending_up,
  'cofrinho': Icons.savings_outlined,
  'pipoca': Icons.movie_outlined,
  'tv': Icons.tv,
  'musica': Icons.music_note_outlined,
  'jogo': Icons.sports_esports_outlined,
  'educacao': Icons.school_outlined,
  'livro': Icons.menu_book_outlined,
  'pata': Icons.pets,
  'camisa': Icons.checkroom,
  'beleza': Icons.auto_awesome_outlined,
  'academia': Icons.fitness_center,
  'bebe': Icons.child_friendly_outlined,
  'presente': Icons.card_giftcard,
  'viagem': Icons.flight,
  'cafe': Icons.coffee_outlined,
  'celular': Icons.smartphone,
  'cartao': Icons.credit_card,
  'ferramenta': Icons.build_outlined,
  'recibo': Icons.receipt_long_outlined,
  'outros': Icons.more_horiz,
};

IconData iconeDaChave(String? chave) => _icones[chave] ?? Icons.more_horiz;

/// Chaves de cor na ordem do site (src/lib/categorias/cores.ts).
List<String> get chavesDeCor => _cores.keys.toList();

/// Rotulos das cores pra mostrar na escolha.
const Map<String, String> rotulosDeCor = {
  'azul': 'Azul',
  'laranja': 'Laranja',
  'agua': 'Verde-água',
  'amarelo': 'Amarelo',
  'magenta': 'Rosa',
  'verde': 'Verde',
  'violeta': 'Violeta',
  'vermelho': 'Vermelho',
  'cinza': 'Cinza',
};

/// Chaves de icone na ordem do site (src/lib/categorias/icones.ts).
List<String> get chavesDeIcone => _icones.keys.toList();
