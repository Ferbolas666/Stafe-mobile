# Appetite Mobile

Aplicativo móvel Flutter para gerenciamento de pedidos, carrinho e fluxo
da cozinha — front-end mobile do sistema Appetite.

## Visão geral

O projeto contém a versão mobile (Android / iOS / Web) do sistema de
pedidos. Principais responsabilidades do app:

- Autenticação de usuários (login)
- Tela inicial com menu e navegação
- Visualização e gerenciamento do carrinho (`pages/carrinho`)
- Criação e acompanhamento de pedidos (`pages/pedido`)
- Histórico de pedidos (`pages/historico`)
- Interface da cozinha para staff (`pages/cozinha`)
- Configurações do usuário (`pages/configuracoes`)
- Integração com serviços remotos e banco Postgres (`lib/services`)
- Uso de câmera para captura de imagens (`lib/widgets/camera_screen.dart`)

## Estrutura principal

- Código de entrada: [lib/main.dart](lib/main.dart)
- Rotas e tema: [lib/core/routes/app_routes.dart](lib/core/routes/app_routes.dart), [lib/core/theme/app_theme.dart](lib/core/theme/app_theme.dart)
- Páginas: [lib/pages](lib/pages)
- Providers (estado): [lib/providers](lib/providers)
- Serviços (API / Postgres): [lib/services](lib/services)
- Widgets reutilizáveis: [lib/widgets](lib/widgets)
- Dependências e metadados: [pubspec.yaml](pubspec.yaml)

## Pré-requisitos

- Flutter SDK (versão compatível com este projeto).
- Android SDK / emulador para Android.
- Xcode + CocoaPods para build em iOS (macOS somente).
- (Opcional) PostgreSQL se for usar conexões diretas ao banco de dados.

## Configuração rápida (desenvolvimento)

1. Clone o repositório:

```bash
git clone <repo-url>
cd appetite-mobile
```

2. Instale dependências Flutter:

```bash
flutter pub get
```

3. Configure variáveis/arquivos locais:

- `android/key.properties`: chave de assinatura (apenas para builds release).
- `android/local.properties`: caminho do SDK Android (gerado pelo Android Studio).
- URLs e credenciais do backend / banco: verifique e edite [lib/services/api_service.dart](lib/services/api_service.dart) e [lib/services/postgres_service.dart](lib/services/postgres_service.dart) para apontar para seu ambiente (variáveis como host, port, database, user e senha).

4. Permissões para câmera e rede:

- Android: `android/app/src/main/AndroidManifest.xml` — confirme permissões de `CAMERA` e `INTERNET`.
- iOS: `ios/Runner/Info.plist` — adicione descrições de uso de câmera e rede se necessário.

## Executando o app

- Em um dispositivo ou emulador Android:

```bash
flutter run -d <device-id>
```

- Em iOS (macOS com Xcode configurado):

```bash
flutter run -d <device-id>
```

- Web (se suportado no projeto):

```bash
flutter run -d chrome
```

## Build para produção

- Android APK:

```bash
flutter build apk --release
```

- Android App Bundle (Play Store):

```bash
flutter build appbundle --release
```

- iOS (gere um Archive pelo Xcode após `flutter build ios`):

```bash
flutter build ios --release
```

## Testes

Execute testes unitários e de widget:

```bash
flutter test
```

## Serviços e banco de dados

O app consome serviços definidos em [lib/services](lib/services):

- `api_service.dart` — comunicação HTTP com backend.
- `postgres_service.dart` e `postgres_exec_service.dart` — utilitários para
	conexão/executar comandos em Postgres (se aplicável).

Configure as credenciais e endpoints no código ou por variáveis de
ambiente conforme sua arquitetura. Se houver um backend separado, o app
deve apontar para o `API_BASE_URL` desse backend.

## Notas sobre desenvolvimento

- Estado e lógica: veja [lib/providers](lib/providers) para `auth`, `carrinho` e `menu`.
- Páginas principais: [lib/pages/home/home_page.dart](lib/pages/home/home_page.dart), [lib/pages/login/login_page.dart](lib/pages/login/login_page.dart), [lib/pages/carrinho/carrinho_page.dart](lib/pages/carrinho/carrinho_page.dart).
- Widget de câmera: [lib/widgets/camera_screen.dart](lib/widgets/camera_screen.dart).

## Depuração e logs

- Use `flutter run` para ver logs em tempo real.
- Para checar erros de compilação ou lint, configure seu editor com as
	regras do projeto (ex.: `analysis_options.yaml`).

## Contribuição

- Abra uma issue para discutir mudanças maiores.
- Crie branches temáticos (`feature/...`, `fix/...`) e envie PRs.

## Contato / Próximos passos

Se quiser, posso:

- Ajustar o README com exemplos de `env` e templates de `key.properties`.
- Adicionar scripts de automação (makefile / scripts de CI).

---
Atualizei este README com instruções de setup, execução e referência ao
código. Me diga se quer que eu gere exemplos de configuração ou um
modelo de arquivo `.env`/`key.properties`.
