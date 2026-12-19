/// Endereco do servidor Next.js. Passe na hora de rodar/compilar:
///   flutter run --dart-define=API_URL=https://seu-dominio.vercel.app
/// O padrao (10.0.2.2) e o "localhost do computador" visto de dentro do
/// emulador Android -- serve pra desenvolver com `npm run dev` rodando.
const String apiUrl = String.fromEnvironment('API_URL', defaultValue: 'http://10.0.2.2:3000');
