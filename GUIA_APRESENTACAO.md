# Guia: configurar, testar e apresentar

Siga as partes na ordem. As partes 1 e 2 são feitas **uma vez só**.

---

## Parte 1. Configurar o Firebase (você faz no navegador, ~10 min)

Use a mesma conta Google que está logada no Firebase CLI (confira com `firebase login:list`).

1. Abra https://console.firebase.google.com e clique em **Criar um projeto**.
   - Nome: `batalha-naval` (o Firebase pode acrescentar um sufixo, ex.: `batalha-naval-a1b2c`; esse é o **ID do projeto**, anote).
   - Google Analytics: pode **desativar** (não é necessário).
   - Clique em **Criar projeto** e aguarde.
2. Menu lateral **Criação (Build) > Authentication** > **Vamos começar**.
   - Aba **Método de login** > **Anônimo** > ligue a chave **Ativar** > **Salvar**.
3. Menu **Criação > Firestore Database** > **Criar banco de dados**.
   - Se perguntar a edição, escolha **Standard**.
   - Local: `southamerica-east1 (São Paulo)`.
   - Modo: **produção** > **Criar**.
4. Menu **Executar (Run) > Crashlytics**. Se aparecer um botão **Ativar o Crashlytics**, clique nele.
   (Se a página pedir para registrar um app primeiro, faça o passo 5 e volte aqui.)

## Parte 2. Ligar o app ao Firebase (terminal, ~3 min)

Abra o terminal **na pasta do projeto** (`mobile-final`) e rode, trocando o ID:

```
flutterfire configure --project=SEU-ID-DO-PROJETO --platforms=android
```

- Se perguntar algo, aceite o padrão com **Enter**.
- Ele cria `lib/firebase_options.dart`, `android/app/google-services.json` e configura o Crashlytics no Gradle.

Depois publique as regras de segurança:

```
firebase deploy --only firestore:rules --project SEU-ID-DO-PROJETO
```

> Se preferir, me mande só o **ID do projeto** que eu rodo esses dois comandos e confiro o build.

Se o build reclamar de licenças do Android, rode `flutter doctor --android-licenses` e responda `y` em tudo.

## Parte 3. Rodar nas duas instâncias

Já existem dois emuladores: **Pixel_9** e **Jogador_2** (criei o segundo para você).

```
flutter emulators --launch Pixel_9
flutter emulators --launch Jogador_2
flutter devices
```

O `flutter devices` mostra os ids (ex.: `emulator-5554` e `emulator-5556`). Em **dois terminais**:

```
flutter run -d emulator-5554
flutter run -d emulator-5556
```

> **Recomendado: 1 emulador + seu celular.** No teste, com dois emuladores o PC ficou com só 1,4 GB de RAM livre e as conexões em tempo real caíam a cada poucos segundos (atualizações chegavam com 30–80 s de atraso). Com um emulador só, não houve nenhuma queda.
> Para o celular, use o arquivo `BatalhaNaval.apk` da pasta do projeto (instruções na conversa / Parte 3.1).
> Se precisar de dois emuladores, feche antes Chrome, Docker e outros programas pesados.

### Parte 3.1. Instalar no celular (Android)

1. Pegue o arquivo `BatalhaNaval.apk` (pasta do projeto). Jeitos fáceis: app do **OneDrive** no celular (a pasta já sincroniza), cabo USB copiando para "Download", ou enviando para você mesmo (Drive, WhatsApp, Telegram).
2. Toque no arquivo no celular. O Android pede para **permitir instalar apps desta fonte**: permita.
3. Se o Play Protect avisar "app desconhecido", toque em **Mais detalhes > Instalar mesmo assim**.
4. Abra o **Batalha Naval**. O celular precisa de internet (Wi-Fi ou dados); não precisa estar na mesma rede do PC.

Para gerar um APK novo depois de mudar o código: `flutter build apk --release --dart-define=CRASH_TEST=true` (o `CRASH_TEST` deixa a tela de testes do Crashlytics disponível).

### Se a tela parar de atualizar

O app tem um "vigia": a cada 6 s ele confere a sala direto no servidor. Se a tela estiver desatualizada por duas conferências seguidas, ele reinicia a conexão sozinho (pode aparecer a faixa laranja "Sem conexão" por um instante).

**Teste rápido:** emulador 1 > nome > **Criar sala** > aparece o código. Emulador 2 > nome > digita o código > **Entrar com código**. Os dois vão para o posicionamento ao mesmo tempo.

No console do Firebase, **Authentication > Usuários** deve mostrar 2 usuários anônimos, e **Firestore > Dados** mostra `rooms/{código}` mudando em tempo real.

## Parte 4. Gerar as evidências do Crashlytics (faça no DIA ANTERIOR)

Os relatórios podem demorar alguns minutos para aparecer. Gere antes e confira.

1. Rode o app em um emulador (`flutter run -d emulator-5554`).
2. Na tela inicial, toque no ícone de **inseto** (canto superior direito). Só aparece em ambiente de desenvolvimento.
3. Toque, nesta ordem:
   1. **Definir chaves personalizadas e log**
   2. **Registrar erro NÃO FATAL**
   3. **Erro Dart NÃO TRATADO**
   4. **CRASH controlado**: o app fecha.
4. **Abra o app de novo** pelo ícone no emulador. O relatório do crash é enviado nessa abertura.
5. Espere de 5 a 10 minutos. No console: **Crashlytics > Problemas (Issues)**. Devem aparecer:
   - `FormatException: Teste não fatal...` (tipo **Não fatal**)
   - `StateError: Teste: erro Dart não tratado...` (tipo **Fatal**)
   - o crash nativo de teste (`FirebaseCrashlyticsTestException` / "Test crash") (tipo **Fatal**)
6. Clique em cada um e tire **prints** de:
   - lista de problemas com o nome do app (`com.batalhanaval.batalha_naval`);
   - detalhe com **stack trace**, **horário**, **versão do app** (`1.0.0 (1)`), modelo do aparelho e sistema;
   - abas **Chaves** (`roomCode`, `statusSala`) e **Registros/Logs**.

> Se nada aparecer depois de 15 min: confirme que o app abriu de novo depois do crash, que o emulador tem internet e que a Parte 2 foi feita. Em último caso, rode em release: `flutter run --release --dart-define=CRASH_TEST=true`.

## Parte 5. Testes manuais de robustez (anote o resultado)

| Teste | Como fazer | Esperado |
|---|---|---|
| Sala inexistente | Entrar com código `AAAAA` | "Sala não encontrada. Confira o código." |
| Sala cheia | Com uma partida em andamento, um 3º aparelho tenta entrar | "Sala cheia: a partida já tem dois jogadores." |
| Tiro fora da vez | Tocar no tabuleiro inimigo na vez do adversário | "Aguarde: é a vez do adversário." |
| Tiro repetido | Tocar numa célula já atingida | "Você já atirou em B4. Escolha outra célula." |
| Pronto simultâneo | Tocar "Pronto" nos dois quase juntos | Os dois vão para a partida normalmente |
| Abandono | No meio da partida, voltar > **Sair** | O outro vê "O adversário saiu da partida." |
| Sem internet | Desligar o Wi-Fi do emulador durante a partida | Faixa laranja "Sem conexão. Tentando reconectar..." e volta sozinho |
| Reentrada | Fechar o app (sem sair da partida) e abrir de novo | Cartão "Partida em andamento" na tela inicial |

---

## Parte 6. Roteiro da apresentação (~8 min)

1. **Conceito, regras e tecnologia (1–2 min).** "Batalha Naval 6x6, frota de 3 navios (3, 2 e 2 casas), turnos alternados, vence quem afundar a frota inteira. Flutter, Firebase Auth anônimo, Firestore e Crashlytics, tudo no plano gratuito." Pode mostrar o botão **?** (Como jogar).
2. **Duas instâncias.** Abra os dois emuladores. A cria a sala e mostra o código; B entra com o código.
3. **Partida completa.** Aleatório > Pronto nos dois > alterne tiros mostrando "Sua vez/Vez do adversário", "Água/Acertou/Afundou" e o contador de navios > afunde tudo > mostre "Você venceu!" num e "Você perdeu!" no outro.
   *Dica:* são só 7 células por frota; a partida leva poucos minutos. Para ser rápido, o jogador que vai vencer pode olhar o tabuleiro do outro emulador.
4. **Crashlytics.** Mostre `lib/main.dart` (os handlers), o console com o app e as ocorrências **já registradas** (Parte 4). Se der tempo, dispare um erro não fatal ao vivo pela tela do inseto.
5. **Fechamento.** Explique o compartilhamento de estado e como o Crashlytics ajuda na manutenção (abaixo).

Plano B: tenha os prints do console e um vídeo curto de uma partida, caso a internet do laboratório falhe.

---

## Parte 7. O que você precisa saber explicar

### Como o estado multiplayer é compartilhado
- Os dois apps **escutam o mesmo documento** `rooms/{código}` no Firestore (`snapshots()`). Quando um grava, o outro recebe a mudança em tempo real e redesenha a tela.
- A `RoomScreen` decide a etapa pelo campo `status` (waiting → placing → playing → finished/abandoned), por isso as duas telas avançam juntas.
- **Navios ficam em um documento privado** `boards/{uid}`: as regras do Firestore só deixam o dono ler. O adversário não tem como ver seus navios.
- **Quem resolve o tiro é o defensor**, porque só ele conhece o próprio tabuleiro. O atirador cria o tiro `pending`; o defensor calcula e grava o resultado e passa a vez, numa única transação.
- **Transações** evitam conflitos: só um convidado entra na sala, o "Pronto" simultâneo funciona, ninguém atira fora da vez nem duas vezes na mesma célula.
- Não há servidor próprio: o Firestore é o "árbitro" do estado.

### Crash x erro não fatal x evento de uso
- **Crash (fatal):** o app fecha (ou o erro não foi tratado). É o pior para o usuário. No app: `FirebaseCrashlytics.instance.crash()` e erros não tratados capturados pelo `FlutterError.onError` / `PlatformDispatcher.onError`.
- **Erro não fatal:** exceção que o código capturou (`try/catch`) e registrou com `recordError(..., fatal: false)`. O app continua funcionando, mas a equipe fica sabendo. No app: falhas de conexão com o Firestore.
- **Evento de uso (analytics):** registro de comportamento (abriu tela, iniciou partida). Não é erro e pertence ao Google Analytics; **não substitui** o Crashlytics.

### Dados que o Crashlytics mostra
Tipo e mensagem do erro, **stack trace** (arquivo e linha), data e hora, **versão do app**, modelo do aparelho, versão do Android, quantas vezes ocorreu e quantos usuários foram afetados, **chaves personalizadas** (`roomCode`, `statusSala`), **logs** (ex.: "Tiro em B4 na sala K7QXM") e o identificador do usuário (uid anônimo).

### Como o monitoramento ajuda na manutenção
Mostra **onde** (stack trace) e **quando** o app falha, **agrupa** erros iguais, mostra **qual versão** tem o problema e **com que frequência** acontece. Com isso a equipe prioriza o que corrigir primeiro. As chaves mostram em que etapa da partida o erro ocorreu.

### Perguntas prováveis do professor
- **"Um jogador pode trapacear?"** Em tese, um app modificado poderia mentir no resultado do tiro, porque o defensor resolve no próprio aparelho. Em produção, o tiro seria validado no servidor (Cloud Functions, plano pago). Os navios, porém, ficam protegidos: o adversário não consegue ler.
- **"E se os dois tocarem ao mesmo tempo?"** Transações no Firestore: só uma operação válida passa; a outra recebe o estado novo e é recusada com mensagem.
- **"E se cair a internet?"** O Firestore reconecta sozinho; o app mostra a faixa "Sem conexão" e continua quando volta. Erros de conexão viram erros não fatais no Crashlytics.
- **"Onde está a lógica do jogo?"** Em `lib/domain`, em Dart puro, sem Firebase, com 17 testes automatizados (`flutter test`).
- **"Por que login anônimo?"** Cada aparelho ganha um `uid` sem pedir dados pessoais; ele identifica o jogador nas regras de segurança.

---

## Checklist final contra o enunciado

- [ ] Firebase configurado (Parte 1 e 2) e partida testada em 2 instâncias
- [ ] Prints do Crashlytics: 1 não fatal + 1 crash, com stack trace e versão
- [ ] `RESUMO.md` com nomes, turma e data preenchidos
- [ ] Demonstração ensaiada 2 vezes (de preferência no laboratório)
- [ ] Vídeo curto de uma partida como plano B
