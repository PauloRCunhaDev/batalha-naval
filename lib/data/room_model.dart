import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/constants.dart';
import '../domain/shot_result.dart';

/// Estados possíveis de uma sala.
enum RoomStatus { waiting, placing, playing, finished, abandoned }

RoomStatus roomStatusFromName(String? name) => RoomStatus.values.firstWhere(
      (s) => s.name == name,
      orElse: () => RoomStatus.abandoned,
    );

/// Documento `rooms/{code}`: estado público e compartilhado da partida.
class Room {
  final String code;
  final RoomStatus status;
  final String hostUid;
  final String hostName;
  final String? guestUid;
  final String? guestName;
  final bool hostReady;
  final bool guestReady;

  /// uid de quem pode atirar agora.
  final String? turn;

  /// id do tiro aguardando resposta do defensor (null se não houver).
  final String? pendingShot;
  final String? winnerUid;

  /// uid de quem saiu da sala (quando status == abandoned).
  final String? leftBy;
  final DateTime? createdAt;

  const Room({
    required this.code,
    required this.status,
    required this.hostUid,
    required this.hostName,
    this.guestUid,
    this.guestName,
    this.hostReady = false,
    this.guestReady = false,
    this.turn,
    this.pendingShot,
    this.winnerUid,
    this.leftBy,
    this.createdAt,
  });

  factory Room.fromMap(String code, Map<String, dynamic> map) {
    return Room(
      code: code,
      status: roomStatusFromName(map['status'] as String?),
      hostUid: map['hostUid'] as String? ?? '',
      hostName: map['hostName'] as String? ?? 'Anfitrião',
      guestUid: map['guestUid'] as String?,
      guestName: map['guestName'] as String?,
      hostReady: map['hostReady'] as bool? ?? false,
      guestReady: map['guestReady'] as bool? ?? false,
      turn: map['turn'] as String?,
      pendingShot: map['pendingShot'] as String?,
      winnerUid: map['winnerUid'] as String?,
      leftBy: map['leftBy'] as String?,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  bool isHost(String uid) => uid == hostUid;
  bool isMember(String uid) => uid == hostUid || uid == guestUid;

  String? opponentUid(String uid) => isHost(uid) ? guestUid : hostUid;
  String opponentName(String uid) =>
      (isHost(uid) ? guestName : hostName) ?? 'Adversário';
  String myName(String uid) =>
      (isHost(uid) ? hostName : guestName) ?? 'Você';

  bool isReady(String uid) => isHost(uid) ? hostReady : guestReady;
  bool opponentReady(String uid) => isHost(uid) ? guestReady : hostReady;

  bool get isActive =>
      status == RoomStatus.waiting ||
      status == RoomStatus.placing ||
      status == RoomStatus.playing;

  /// Resumo do estado da sala. Se o resumo do servidor for diferente do que
  /// a tela mostra, a tela está desatualizada (ver RoomScreen._checkSync).
  String get syncKey => [
        status.name,
        guestUid,
        hostReady,
        guestReady,
        turn,
        pendingShot,
        winnerUid,
      ].join('|');
}

/// Documento `rooms/{code}/shots/{id}`: um tiro.
///
/// O id do documento é `{uidDoAtirador}_{idDaCelula}`. Assim o mesmo
/// jogador nunca consegue registrar dois tiros na mesma célula.
class Shot {
  final String id;
  final String by;
  final int row;
  final int col;
  final ShotResult result;
  final int? sunkSize;
  final List<int> sunkCells;
  final DateTime? createdAt;

  const Shot({
    required this.id,
    required this.by,
    required this.row,
    required this.col,
    required this.result,
    this.sunkSize,
    this.sunkCells = const [],
    this.createdAt,
  });

  int get cellId => cellIdOf(row, col);
  bool get isPending => result == ShotResult.pending;

  static String makeId(String shooterUid, int cellId) => '${shooterUid}_$cellId';

  factory Shot.fromMap(String id, Map<String, dynamic> map) {
    return Shot(
      id: id,
      by: map['by'] as String? ?? '',
      row: (map['row'] as num?)?.toInt() ?? 0,
      col: (map['col'] as num?)?.toInt() ?? 0,
      result: shotResultFromName(map['result'] as String?),
      sunkSize: (map['sunkSize'] as num?)?.toInt(),
      sunkCells: (map['sunkCells'] as List? ?? const [])
          .map((e) => (e as num).toInt())
          .toList(),
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() => {
        'by': by,
        'row': row,
        'col': col,
        'result': result.name,
        'sunkSize': sunkSize,
        'sunkCells': sunkCells,
        'createdAt': FieldValue.serverTimestamp(),
      };
}

/// Sala + informação de conexão (se os dados vieram só do cache local).
class RoomSnapshot {
  final Room? room;
  final bool fromCache;
  const RoomSnapshot(this.room, {required this.fromCache});
}
