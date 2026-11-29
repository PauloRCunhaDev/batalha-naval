# Batalha Naval Multiplayer (Flutter + Firebase)

Projeto final de Programação Mobile. Jogo de Batalha Naval para 2 jogadores
humanos, por turnos, sincronizado pelo Cloud Firestore e monitorado pelo
Firebase Crashlytics.

- `RESUMO.md` é o resumo para entregar ao professor.
- `GUIA_APRESENTACAO.md` é o roteiro da demonstração e o que você precisa saber explicar.

## Estrutura

```
lib/
  main.dart                     # inicia o Firebase e liga os handlers do Crashlytics
  firebase_options.dart         # gerado pelo "flutterfire configure"
  core/constants.dart           # tamanho do tabuleiro (6) e frota (3, 2, 2)
  core/app_config.dart          # quando a tela de testes do Crashlytics aparece
  domain/                       # regras do jogo em Dart puro (sem Firebase)
    ship.dart  board.dart  shot_result.dart
  data/
    auth_service.dart           # login anônimo
    room_model.dart             # Room e Shot (fromMap/toMap)
    room_service.dart           # criar/entrar na sala, pronto, tiros, sair (transações)
    session_store.dart          # guarda nome e sala atual no aparelho (reentrada)
    services.dart               # instâncias únicas dos serviços
  ui/
    home_screen.dart            # nome, Criar sala, Entrar com código
    room_screen.dart            # escuta a sala e mostra a etapa certa pelo status
    lobby_screen.dart           # código em destaque + aguardando adversário
    placement_screen.dart       # Aleatório / Pronto
    game_screen.dart            # tabuleiros, turno, tiros (e resolução como defensor)
    result_screen.dart          # Você venceu / Você perdeu
    debug_crashlytics_screen.dart  # testes do Crashlytics (só em desenvolvimento)
    widgets/board_grid.dart     # grade 6x6 com coordenadas e legenda
test/board_test.dart            # 13 testes da lógica do jogo
test/ui_and_model_test.dart     # 4 testes (modelos e grade do tabuleiro)
firestore.rules                 # regras de segurança do Firestore
```

## Configuração (uma vez)

1. Criar o projeto no console do Firebase e ativar **Authentication > Anônimo**,
   **Firestore Database** e **Crashlytics** (passo a passo no `GUIA_APRESENTACAO.md`, parte 1).
2. Na pasta do projeto:
   ```
   flutterfire configure --project=<ID_DO_PROJETO> --platforms=android
   ```
   Isso substitui `lib/firebase_options.dart`, cria `android/app/google-services.json`
   e adiciona os plugins do Google Services e do Crashlytics no Gradle.
3. Publicar as regras do Firestore:
   ```
   firebase deploy --only firestore:rules --project <ID_DO_PROJETO>
   ```
   (ou copie o conteúdo de `firestore.rules` em Console > Firestore > Regras > Publicar).

## Rodar

```
flutter emulators --launch Pixel_9
flutter emulators --launch Jogador_2
flutter devices                      # anote os ids (ex.: emulator-5554 e emulator-5556)
flutter run -d emulator-5554         # terminal 1
flutter run -d emulator-5556         # terminal 2
```

## Verificações

```
flutter analyze
flutter test
flutter build apk --release          # APK em build/app/outputs/flutter-apk/app-release.apk
```

A tela de testes do Crashlytics (ícone de inseto na tela inicial) aparece em modo debug.
Para tê-la num build release (sem depurador):
`flutter run --release --dart-define=CRASH_TEST=true`.
