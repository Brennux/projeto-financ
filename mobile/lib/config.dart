import 'package:flutter/foundation.dart';

/// Endereco do servidor Next.js. Passe na hora de rodar/compilar:
///   flutter run --dart-define=API_URL=https://seu-dominio.vercel.app
/// O padrao (10.0.2.2) e o "localhost do computador" visto de dentro do
/// emulador Android -- serve pra desenvolver com `npm run dev` rodando.
///
/// No navegador (PWA) o app e servido pelo proprio site em /app/, entao sem
/// API_URL ele fala com o mesmo dominio de onde foi aberto.
const String _apiUrlDefinida = String.fromEnvironment('API_URL');

final String apiUrl = _apiUrlDefinida.isNotEmpty
    ? _apiUrlDefinida
    : kIsWeb
        ? Uri.base.origin
        : 'http://10.0.2.2:3000';
