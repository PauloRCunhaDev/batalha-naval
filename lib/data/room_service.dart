import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';

import '../core/constants.dart';
import '../domain/board.dart';
import '../domain/shot_result.dart';
import 'auth_service.dart';
import 'room_model.dart';

/// Erro "esperado" com mensagem amigável para mostrar ao jogador.
class RoomException implements Exception {
  final String message;
  RoomException(this.message);
  @override
  String toString() => message;
}

/// Toda a comunicação multiplayer passa por aqui (Cloud Firestore).
///
/// Estrutura no banco:
///   rooms/{code}                 estado público da sala (os dois leem)
///   rooms/{code}/boards/{uid}    navios do jogador (só o dono lê)
///   rooms/{code}/shots/{id}      histórico de tiros
///
/// As operações que dependem do estado atual (criar, entrar, ficar pronto,
/// atirar, resolver tiro) usam TRANSAÇÕES, evitando condições de corrida.
class RoomService {
  final FirebaseFirestore _db;
  final AuthService _auth;
  final Random _random;

  RoomService(
    this._auth, {
    FirebaseFirestore? db,
    Random? random,
  })  : _db = db ?? FirebaseFirestore.instance,
        _random = random ?? Random.secure();

  // ---------------------------------------------------------------------------
  // Referências
  // ---------------------------------------------------------------------------

  DocumentReference<Map<String, dynamic>> _roomRef(String code) =>
      _db.collection('rooms').doc(code);

  DocumentReference<Map<String, dynamic>> _boardRef(String code, String uid) =>
      _roomRef(code).collection('boards').doc(uid);

  CollectionReference<Map<String, dynamic>> _shotsRef(String code) =>
      _roomRef(code).collection('shots');

  static String normalizeCode(String code) => code.trim().toUpperCase();

  String _generateCode() => List.generate(
        roomCodeLength,
        (_) => roomCodeChars[_random.nextInt(roomCodeChars.length)],
      ).join();

  // ---------------------------------------------------------------------------
  // Criar e entrar
  // ---------------------------------------------------------------------------

  /// Cria uma sala nova e devolve o código. Se o código sorteado já existir,
  /// sorteia outro (verificação feita dentro de uma transação).
  Future<String> createRoom(String name) => _guard('criar a sala', () async {
        final uid = _auth.uid;
        for (var attempt = 0; attempt < 10; attempt++) {
          final code = _generateCode();
          final ref = _roomRef(code);
          final created = await _db.runTransaction<bool>((tx) async {
            final snap = await tx.get(ref);
            if (snap.exists) return false;
            tx.set(ref, {
              'status': RoomStatus.waiting.name,
              'hostUid': uid,
              'hostName': name,
              'guestUid': null,
              'guestName': null,
              'hostReady': false,
              'guestReady': false,
              'turn': null,
              'pendingShot': null,
              'winnerUid': null,
              'leftBy': null,
              'createdAt': FieldValue.serverTimestamp(),
            });
            return true;
          });
          if (created) {
            _log('Sala $code criada');
            return code;
          }
        }
        throw RoomException('Não foi possível gerar um código. Tente de novo.');
      }, retryIfUnavailable: true);

  /// Entra na sala [rawCode] como convidado. A transação garante que só um
  /// convidado consegue entrar, mesmo que dois tentem ao mesmo tempo.
  Future<String> joinRoom(String rawCode, String name) =>
      _guard('entrar na sala', () async {
        final code = normalizeCode(rawCode);
        if (code.length != roomCodeLength) {
          throw RoomException('O código deve ter $roomCodeLength caracteres.');
        }
        final uid = _auth.uid;
        final ref = _roomRef(code);
        final error = await _db.runTransaction<String?>((tx) async {
          final snap = await tx.get(ref);
          if (!snap.exists) return 'Sala não encontrada. Confira o código.';
          final room = Room.fromMap(code, snap.data()!);
          if (room.isMember(uid)) return null; // já estava na sala (reentrada)
          if (room.status == RoomStatus.finished ||
              room.status == RoomStatus.abandoned) {
            return 'Esta sala já foi encerrada.';
          }
          if (room.status != RoomStatus.waiting || room.guestUid != null) {
            return 'Sala cheia: a partida já tem dois jogadores.';
          }
          tx.update(ref, {
            'guestUid': uid,
            'guestName': name,
            'status': RoomStatus.placing.name,
          });
          return null;
        });
        if (error != null) throw RoomException(error);
        _log('Entrou na sala $code');
        return code;
      }, retryIfUnavailable: true);

  // ---------------------------------------------------------------------------
  // Leitura em tempo real
  // ---------------------------------------------------------------------------

  /// Escuta a sala. `fromCache == true` indica que o app está sem conexão
  /// com o servidor e mostrando o último estado conhecido.
  Stream<RoomSnapshot> watchRoom(String code) {
    return _roomRef(code).snapshots(includeMetadataChanges: true).map(
          (snap) => RoomSnapshot(
            snap.exists ? Room.fromMap(code, snap.data()!) : null,
            fromCache: snap.metadata.isFromCache,
          ),
        );
  }

  /// Escuta todos os tiros da sala, em ordem de criação.
  Stream<List<Shot>> watchShots(String code) {
    return _shotsRef(code).snapshots().map((query) {
      final shots =
          query.docs.map((d) => Shot.fromMap(d.id, d.data())).toList();
      // Tiros ainda não confirmados pelo servidor (createdAt nulo) vão por último.
      final future = DateTime(9999);
      shots.sort((a, b) =>
          (a.createdAt ?? future).compareTo(b.createdAt ?? future));
      return shots;
    });
  }

  /// Lê a sala uma vez (usado para voltar a uma partida em andamento).
  Future<Room?> getRoom(String code) async {
    final snap = await _roomRef(code).get();
    return snap.exists ? Room.fromMap(code, snap.data()!) : null;
  }

  /// Lê a sala DIRETO DO SERVIDOR (por uma transação só de leitura), sem
  /// depender do listener em tempo real. Usado para detectar tela desatualizada.
  Future<Room?> fetchRoomFromServer(String code) {
    return _db.runTransaction<Room?>((tx) async {
      final snap = await tx.get(_roomRef(code));
      return snap.exists ? Room.fromMap(code, snap.data()!) : null;
    }, timeout: const Duration(seconds: 8));
  }

  /// Derruba e reabre a conexão com o Firestore. Os listeners são refeitos
  /// e recebem o estado atual do servidor.
  Future<void> restartConnection() async {
    _log('Listener desatualizado: reiniciando conexão');
    await _db.disableNetwork();
    await _db.enableNetwork();
  }

  /// Lê o próprio tabuleiro (documento privado).
  Future<Board?> getMyBoard(String code) => _guard('carregar o tabuleiro',
          () async {
        final snap = await _boardRef(code, _auth.uid).get();
        return snap.exists ? Board.fromMap(snap.data()!) : null;
      });

  // ---------------------------------------------------------------------------
  // Posicionamento
  // ---------------------------------------------------------------------------

  /// Salva o tabuleiro (privado) e marca o jogador como pronto, na mesma
  /// transação. O último a ficar pronto muda o status para `playing`.
  Future<void> setReady(String code, Board board) =>
      _guard('confirmar o posicionamento', () async {
        if (!Board.validate(board.ships)) {
          throw RoomException('Posicionamento inválido.');
        }
        final uid = _auth.uid;
        final ref = _roomRef(code);
        final error = await _db.runTransaction<String?>((tx) async {
          final snap = await tx.get(ref);
          if (!snap.exists) return 'Sala não encontrada.';
          final room = Room.fromMap(code, snap.data()!);
          if (!room.isMember(uid)) return 'Você não faz parte desta sala.';
          if (room.status != RoomStatus.placing) {
            return 'A fase de posicionamento já terminou.';
          }
          tx.set(_boardRef(code, uid), {
            ...board.toMap(),
            'received': <int>[], // células já atingidas pelo adversário
          });
          final updates = <String, dynamic>{
            room.isHost(uid) ? 'hostReady' : 'guestReady': true,
          };
          if (room.opponentReady(uid)) {
            updates['status'] = RoomStatus.playing.name;
            updates['turn'] = room.hostUid; // o anfitrião começa
            updates['pendingShot'] = null;
          }
          tx.update(ref, updates);
          return null;
        });
        if (error != null) throw RoomException(error);
        _log('Pronto na sala $code');
      });

  // ---------------------------------------------------------------------------
  // Tiros
  // ---------------------------------------------------------------------------

  /// Dispara um tiro. Só funciona se for a vez do jogador, se não houver
  /// tiro pendente e se a célula ainda não foi atingida por ele.
  Future<void> fireShot(String code, int cellId) =>
      _guard('disparar', () async {
        final uid = _auth.uid;
        final roomRef = _roomRef(code);
        final shotRef = _shotsRef(code).doc(Shot.makeId(uid, cellId));
        final error = await _db.runTransaction<String?>((tx) async {
          final roomSnap = await tx.get(roomRef);
          final shotSnap = await tx.get(shotRef);
          if (!roomSnap.exists) return 'Sala não encontrada.';
          final room = Room.fromMap(code, roomSnap.data()!);
          if (room.status != RoomStatus.playing) {
            return 'A partida não está em andamento.';
          }
          if (room.turn != uid) return 'Não é a sua vez.';
          if (room.pendingShot != null) {
            return 'Aguarde o resultado do tiro anterior.';
          }
          if (shotSnap.exists) return 'Você já atirou nessa célula.';
          tx.set(
            shotRef,
            Shot(
              id: shotRef.id,
              by: uid,
              row: rowOf(cellId),
              col: colOf(cellId),
              result: ShotResult.pending,
            ).toMap(),
          );
          tx.update(roomRef, {'pendingShot': shotRef.id});
          return null;
        });
        if (error != null) throw RoomException(error);
        _log('Tiro em ${cellLabel(cellId)} na sala $code');
      });

  /// Chamado pelo DEFENSOR quando existe um tiro pendente contra ele.
  /// Só o defensor conhece o próprio tabuleiro, então é ele quem calcula
  /// o resultado. Na mesma transação: atualiza o tiro, o tabuleiro privado
  /// e a sala (passa a vez ou encerra a partida).
  Future<void> resolvePendingShot(String code, String shotId) =>
      _guard('responder ao tiro', () async {
        final uid = _auth.uid;
        final roomRef = _roomRef(code);
        final shotRef = _shotsRef(code).doc(shotId);
        final boardRef = _boardRef(code, uid);
        await _db.runTransaction<void>((tx) async {
          final roomSnap = await tx.get(roomRef);
          final shotSnap = await tx.get(shotRef);
          final boardSnap = await tx.get(boardRef);
          if (!roomSnap.exists || !shotSnap.exists || !boardSnap.exists) {
            return;
          }
          final room = Room.fromMap(code, roomSnap.data()!);
          if (room.status != RoomStatus.playing || room.pendingShot != shotId) {
            return; // já foi resolvido
          }
          final shot = Shot.fromMap(shotId, shotSnap.data()!);
          if (shot.by == uid || !shot.isPending) return; // não sou o defensor

          final boardData = boardSnap.data()!;
          final board = Board.fromMap(boardData);
          final received = (boardData['received'] as List? ?? const [])
              .map((e) => (e as num).toInt())
              .toList();
          final outcome = board.resolveShot(shot.cellId, received);

          tx.update(shotRef, {
            'result': outcome.result.name,
            'sunkSize': outcome.sunkSize,
            'sunkCells': outcome.sunkCells,
            'resolvedAt': FieldValue.serverTimestamp(),
          });
          tx.update(boardRef, {
            'received': [...received, shot.cellId],
          });
          tx.update(roomRef, {
            'pendingShot': null,
            // O turno sempre alterna: quem defendeu agora atira.
            'turn': outcome.gameOver ? null : uid,
            if (outcome.gameOver) 'status': RoomStatus.finished.name,
            if (outcome.gameOver) 'winnerUid': shot.by,
          });
        });
      });

  // ---------------------------------------------------------------------------
  // Sair
  // ---------------------------------------------------------------------------

  /// Sai da sala: se a partida não terminou, ela vira `abandoned` e o
  /// adversário vê "Adversário saiu". Nunca lança erro para não travar a saída.
  Future<void> leaveRoom(String code) async {
    try {
      final uid = _auth.uid;
      final ref = _roomRef(code);
      await _db.runTransaction<void>((tx) async {
        final snap = await tx.get(ref);
        if (!snap.exists) return;
        final room = Room.fromMap(code, snap.data()!);
        if (!room.isMember(uid)) return;
        if (room.status == RoomStatus.finished ||
            room.status == RoomStatus.abandoned) {
          return;
        }
        tx.update(ref, {
          'status': RoomStatus.abandoned.name,
          'leftBy': uid,
          'pendingShot': null,
        });
      }, timeout: const Duration(seconds: 8));
      _log('Saiu da sala $code');
    } catch (e, s) {
      unawaited(FirebaseCrashlytics.instance
          .recordError(e, s, reason: 'Falha ao sair da sala', fatal: false));
    }
  }

  // ---------------------------------------------------------------------------
  // Tratamento de erros
  // ---------------------------------------------------------------------------

  /// Executa [body] convertendo falhas em [RoomException] com mensagem clara.
  /// Erros inesperados são registrados no Crashlytics como NÃO FATAIS.
  /// Com [retryIfUnavailable], tenta de novo (até 2 vezes) quando a conexão
  /// falha momentaneamente. Só é usado em operações seguras de repetir
  /// (criar e entrar na sala).
  Future<T> _guard<T>(
    String action,
    Future<T> Function() body, {
    bool retryIfUnavailable = false,
  }) async {
    try {
      if (retryIfUnavailable) {
        for (var attempt = 1;; attempt++) {
          try {
            return await body();
          } on FirebaseException catch (e) {
            if (e.code != 'unavailable' || attempt >= 3) rethrow;
            _log('Conexão indisponível ao $action; tentativa $attempt');
            await Future<void>.delayed(Duration(seconds: attempt));
          }
        }
      }
      return await body();
    } on RoomException {
      rethrow;
    } on FirebaseException catch (e, s) {
      unawaited(FirebaseCrashlytics.instance
          .recordError(e, s, reason: 'Falha ao $action', fatal: false));
      throw RoomException(_friendlyMessage(e.code));
    } on TimeoutException catch (e, s) {
      unawaited(FirebaseCrashlytics.instance
          .recordError(e, s, reason: 'Tempo esgotado ao $action', fatal: false));
      throw RoomException(_friendlyMessage('unavailable'));
    } catch (e, s) {
      unawaited(FirebaseCrashlytics.instance
          .recordError(e, s, reason: 'Erro inesperado ao $action', fatal: false));
      throw RoomException('Erro inesperado ao $action. Tente novamente.');
    }
  }

  String _friendlyMessage(String code) {
    switch (code) {
      case 'unavailable':
      case 'deadline-exceeded':
        return 'Sem conexão com o servidor. Verifique a internet e tente novamente.';
      case 'permission-denied':
        return 'Acesso negado pelo servidor (confira as regras do Firestore).';
      case 'not-found':
        return 'Sala não encontrada.';
      default:
        return 'Erro de comunicação ($code). Tente novamente.';
    }
  }

  void _log(String message) {
    unawaited(FirebaseCrashlytics.instance.log(message));
  }
}
