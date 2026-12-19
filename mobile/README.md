# Financ — app mobile (Flutter)

App Android/iOS do Financ. Usa a mesma conta e o mesmo banco do site: tudo
passa pela API do Next.js (raiz do repositório). Nenhuma regra de negócio
foi duplicada aqui.

## O que tem

- **Login** com a conta do site. O token fica no armazenamento seguro do
  sistema (Keystore/Keychain) e vale 24h, igual à sessão do site.
- **Painel** do mês: saldo, receitas e despesas, gastos por categoria,
  orçamentos, últimos meses e últimos lançamentos.
- **Extrato** do mês agrupado por dia, com busca (descrição, valor, pessoa).
- **Lançar, editar e excluir**, com cartão de crédito e parcelamento. As
  regras são as mesmas do site, porque quem valida é o servidor.

Ainda não tem: cadastro de conta, convites, categorias, orçamentos,
recorrências, gestão de cartões e WhatsApp. Por enquanto essas coisas
continuam sendo feitas pelo site.

## Como o app fala com o servidor

| Rota | Uso |
|---|---|
| `POST /api/mobile/login` | email+senha → `{ token, expiraEm, usuario }` (com o mesmo limite de tentativas do site) |
| `GET /api/mobile/dashboard?mes=YYYY-MM` | dados do painel |
| `GET /api/mobile/transacoes?mes=YYYY-MM&q=` | extrato |
| `GET /api/mobile/categorias`, `GET /api/mobile/cartoes` | opções do formulário |
| `POST /api/transactions`, `PATCH`/`DELETE /api/transactions/:id` | mesmas rotas que o site usa |

Toda chamada manda `Authorization: Bearer <token>`. O servidor aceita esse
cabeçalho em qualquer rota de API (ver `src/lib/auth/dal.ts`).

## Primeira configuração

Precisa de:

- [Flutter SDK](https://docs.flutter.dev/get-started/install) 3.47 ou mais
  novo. Nessa versão o Material saiu do SDK para o pacote `material_ui`,
  então o import usado no app é `package:material_ui/material_ui.dart`.
- JDK 17.
- Android SDK com as licenças aceitas (`sdkmanager --licenses`).
- Para iOS, um Mac com Xcode.

As pastas `android/` e `ios/` já estão no repositório, então basta:

```bash
cd mobile
flutter pub get
flutter analyze
flutter test
```

## Rodando

O endereço do servidor é passado na hora de rodar (ver `lib/config.dart`):

```bash
# Contra o servidor local (npm run dev na raiz). 10.0.2.2 = "localhost" visto do emulador Android
flutter run

# Contra produção
flutter run --dart-define=API_URL=https://SEU-DOMINIO
```

No celular físico em desenvolvimento, use o IP do computador na rede
(`--dart-define=API_URL=http://192.168.x.x:3000`) e rode o Next com
`npm run dev -- -H 0.0.0.0`. Se o Android recusar HTTP sem TLS, adicione
`android:usesCleartextTraffic="true"` na tag `<application>` de
`android/app/src/debug/AndroidManifest.xml` (só no debug).

## Prévia de iPhone no Windows (sem Mac)

Sem Mac não existe simulador de iOS. A prévia roda o app de verdade no
navegador, dentro de uma moldura de iPhone 15 Pro e com o comportamento do
iOS (`PLATAFORMA=ios`: rolagem elástica, transições, gestos). Fontes e
teclado continuam sendo os do computador. Para testar no iOS real é preciso
um Mac ou um build na nuvem (Codemagic, GitHub Actions + TestFlight).

```bash
# com o npm run dev rodando na raiz
flutter build web --base-href /app/ --dart-define=API_URL=http://localhost:8090 --dart-define=PLATAFORMA=ios
node tool/previa_iphone/servidor.mjs
# abra http://localhost:8090
```

O servidor da prévia (`tool/previa_iphone/servidor.mjs`) serve o build web e
repassa `/api/*` para o Next.js. Assim o app e a API ficam na mesma origem e
não é preciso configurar CORS no servidor. Depois de mudar o código, rode o
`flutter build web` de novo e clique em "Recarregar app".

## Gerando o app

```bash
flutter build apk --release --dart-define=API_URL=https://SEU-DOMINIO
flutter build ipa --release --dart-define=API_URL=https://SEU-DOMINIO
```

Para publicar na Play Store ou na App Store ainda faltam o ícone, a
assinatura (keystore no Android, conta de desenvolvedor Apple no iOS) e a
política de privacidade.

## Estrutura

```
lib/
  main.dart                 inicialização, tema, troca login ↔ app
  config.dart               API_URL
  api/api_client.dart       chamadas HTTP, erros, 401 → volta pro login
  api/models.dart           modelos das respostas
  auth/auth_controller.dart sessão (token no armazenamento seguro) + AppScope
  telas/                    login, início (abas), painel, extrato, formulário
  ui/                       formatos (R$, datas), tema, cores/ícones das categorias
  widgets/comuns.dart       linha de lançamento, seletor de mês, estados vazios/erro
```

As cores e os ícones das categorias espelham `src/lib/categorias/cores.ts`
e `icones.ts`. Se aparecer uma chave nova lá, inclua também em
`lib/ui/categoria_visual.dart`. Sem isso, a categoria aparece cinza com
ícone genérico.
