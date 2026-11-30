# Batalha Naval Multiplayer

**Integrantes:** _Paulo Ricardo da Rocha Cunha, João Felipe Soares da Rocha, Murilo Pnatoja Carneiro, Vithor dos Santos Santa Rosa_
**Disciplina:** Programação Mobile | **Turma:** _CC6MA_ | **Data:** _29/11/2026_

## 1. Descrição e regras

Adaptação própria do jogo clássico Batalha Naval, competitivo, por turnos, para 2 jogadores humanos.

- Cada jogador tem um tabuleiro 6x6 (linhas A–F, colunas 1–6) com 3 navios: um de 3 casas e dois de 2 casas.
- Os navios são posicionados no início (sorteio com o botão "Aleatório") e ficam ocultos para o adversário.
- Quem criou a sala começa. Na sua vez, o jogador escolhe uma célula do tabuleiro inimigo.
- O tiro resulta em **Água**, **Acertou** ou **Afundou**. A vez sempre passa para o outro jogador.
- Vence quem afundar todos os navios do adversário primeiro. Os dois veem a tela de resultado.
- Se um jogador sair, a partida é encerrada e o outro vê "O adversário saiu".

## 2. Tecnologia

- **Flutter (Dart)**, Android.
- **Firebase Authentication** (login anônimo, sem cadastro).
- **Cloud Firestore**: banco em tempo real que sincroniza o estado da partida.
- **Firebase Crashlytics**: monitoramento de crashes e erros não fatais.
- Tudo no plano gratuito (Spark), sem servidor próprio e sem Cloud Functions.

## 3. Arquitetura de comunicação

Os dois aparelhos escutam, em tempo real (`snapshots()`), o mesmo documento no Firestore. Nenhum aparelho conversa diretamente com o outro: cada um grava no banco e o outro recebe a mudança.

```
rooms/{código}               estado público: status, jogadores, prontos, turno,
                             tiro pendente, vencedor
rooms/{código}/boards/{uid}  navios do jogador (privado: só o dono lê)
rooms/{código}/shots/{id}    tiros: autor, linha, coluna, resultado
```

**Estados da sala:** `waiting` → (convidado entra) → `placing` → (os dois "Pronto") → `playing` → (frota afundada) → `finished`. Em qualquer etapa, se alguém sair: `abandoned`.

**Ciclo de um tiro:**
1. O atirador (na sua vez) cria um tiro com resultado `pending` e marca a sala com esse tiro pendente.
2. O defensor recebe a mudança, consulta o próprio tabuleiro privado e calcula o resultado.
3. Em uma única transação, o defensor grava o resultado, passa a vez para si e, se foi o último navio, encerra a partida com o vencedor.
4. As duas telas se redesenham a partir do banco.

**Consistência:** criar sala, entrar, ficar pronto, atirar e responder ao tiro usam transações do Firestore, que evitam condições de corrida (ex.: dois convidados na mesma sala, dois "Pronto" simultâneos, tiro fora da vez, tiro repetido). O id de cada tiro é `{uid}_{célula}`, então o mesmo jogador não consegue atirar duas vezes na mesma célula. As regras de segurança do Firestore só deixam o dono ler o próprio tabuleiro e só o defensor gravar o resultado do tiro. Se a conexão em tempo real cair sem aviso, um verificador compara a cada 6 s a sala do servidor com a da tela e reinicia a conexão quando necessário.

## 4. Fluxo da partida

1. Tela inicial: o jogador digita o nome e toca em **Criar sala**.
2. O app mostra um **código de 5 caracteres** (ex.: `K7QXM`).
3. O segundo jogador digita o código e toca em **Entrar com código**.
4. Os dois posicionam os navios e tocam em **Pronto**.
5. Partida: indicador "Sua vez" / "Vez do adversário", resultado de cada tiro, contador de navios restantes.
6. Tela final: **Você venceu!** ou **Você perdeu!**, com botão para voltar ao início.

## 5. Monitoramento com Crashlytics

- Integrado no `main.dart`: erros do Flutter (`FlutterError.onError`) e erros assíncronos (`PlatformDispatcher.onError`) são registrados como fatais.
- Falhas de comunicação com o Firestore são registradas como **erros não fatais**, com uma mensagem amigável para o jogador.
- Chaves personalizadas (`roomCode`, `statusSala`), logs de eventos da partida e identificador do usuário (uid anônimo, sem dados pessoais) dão contexto a cada relatório.
- Tela de testes, disponível apenas em ambiente de desenvolvimento: erro não fatal, erro Dart não tratado e crash controlado. As ocorrências aparecem no console com tipo de erro, horário, versão do app, aparelho e stack trace.

## 6. Limitações conhecidas

- Quem calcula o resultado do tiro é o aparelho do defensor. Um cliente modificado poderia mentir; em produção, a validação deveria ser feita no servidor (Cloud Functions, que exige plano pago).
- Posicionamento dos navios só por sorteio (sem arrastar manualmente).
- Se o defensor ficar sem internet, o tiro fica aguardando até ele reconectar. Se fechar o app, é possível voltar à partida pela tela inicial.
