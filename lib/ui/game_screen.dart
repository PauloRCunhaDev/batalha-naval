import 'dart:async';

import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../data/room_model.dart';
import '../data/room_service.dart';
import '../data/services.dart';
import '../domain/board.dart';
import '../domain/shot_result.dart';
import 'widgets/board_grid.dart';

/// Tela da partida: tabuleiro inimigo (para atirar) e o seu tabuleiro.
///
/// Ciclo do tiro:
/// 1. Na sua vez, você toca numa célula => cria um tiro "pending".
/// 2. O adversário (defensor) percebe o tiro pendente, consulta o próprio
///    tabuleiro e responde (água/acerto/afundou), passando a vez.
/// Este widget também faz o papel de DEFENSOR: quando chega um tiro
/// pendente contra você, ele resolve automaticamente.
class GameView extends StatefulWidget {
  final Room room;
  final String uid;
  const GameView({super.key, required this.room, required this.uid});

  @override
  State<GameView> createState() => _GameViewState();
}

class _GameViewState extends State<GameView> {
  late final Stream<List<Shot>> _shotsStream;
  Board? _myBoard;
  String? _boardError;
  bool _firing = false;
  String? _resolvingShotId;
  Timer? _retryTimer;

  @override
  void initState() {
    super.initState();
    _shotsStream = roomService.watchShots(widget.room.code);
    _loadMyBoard();
    _maybeResolveIncomingShot();
  }

  @override
  void didUpdateWidget(covariant GameView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _maybeResolveIncomingShot();
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadMyBoard() async {
    setState(() => _boardError = null);
    try {
      final board = await roomService.getMyBoard(widget.room.code);
      if (mounted) {
        setState(() {
          _myBoard = board;
          if (board == null) _boardError = 'Tabuleiro não encontrado.';
        });
      }
    } on RoomException catch (e) {
      if (mounted) setState(() => _boardError = e.message);
    }
  }

  /// Papel de DEFENSOR: se existe um tiro pendente e a vez é do adversário,
  /// o tiro foi contra mim => calculo e gravo o resultado.
  void _maybeResolveIncomingShot() {
    final room = widget.room;
    final shotId = room.pendingShot;
    if (shotId == null || room.turn == widget.uid) return;
    if (_resolvingShotId == shotId) return; // já estou resolvendo este tiro
    _resolvingShotId = shotId;
    roomService.resolvePendingShot(room.code, shotId).catchError((_) {
      // Falhou (ex.: sem conexão): tenta de novo em 2 segundos.
      _resolvingShotId = null;
      _retryTimer?.cancel();
      _retryTimer = Timer(const Duration(seconds: 2), () {
        if (mounted) _maybeResolveIncomingShot();
      });
    });
  }

  Future<void> _fire(int cellId, Set<int> alreadyShot) async {
    final room = widget.room;
    String? warning;
    if (room.turn != widget.uid) {
      warning = 'Aguarde: é a vez do adversário.';
    } else if (room.pendingShot != null || _firing) {
      warning = 'Aguarde o resultado do tiro anterior.';
    } else if (alreadyShot.contains(cellId)) {
      warning = 'Você já atirou em ${cellLabel(cellId)}. Escolha outra célula.';
    }
    if (warning != null) {
      _snack(warning);
      return;
    }
    setState(() => _firing = true);
    try {
      await roomService.fireShot(room.code, cellId);
    } on RoomException catch (e) {
      _snack(e.message);
    } finally {
      if (mounted) setState(() => _firing = false);
    }
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
          SnackBar(content: Text(text), duration: const Duration(seconds: 2)));
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Shot>>(
      stream: _shotsStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('Erro ao carregar os tiros: ${snapshot.error}'));
        }
        final shots = snapshot.data;
        if (shots == null) {
          return const Center(child: CircularProgressIndicator());
        }
        return _buildGame(context, shots);
      },
    );
  }

  Widget _buildGame(BuildContext context, List<Shot> shots) {
    final theme = Theme.of(context);
    final room = widget.room;
    final uid = widget.uid;
    final opponent = room.opponentName(uid);

    final myShots = shots.where((s) => s.by == uid).toList();
    final theirShots = shots.where((s) => s.by != uid).toList();

    // ---- Tabuleiro inimigo: só sei o resultado dos meus tiros ----
    final myShotByCell = {for (final s in myShots) s.cellId: s};
    final enemySunkCells = {
      for (final s in myShots)
        if (s.result == ShotResult.sunk) ...s.sunkCells,
    };
    CellView enemyCell(int cellId) {
      if (enemySunkCells.contains(cellId)) return CellView.sunk;
      final shot = myShotByCell[cellId];
      if (shot == null) return CellView.water;
      return switch (shot.result) {
        ShotResult.pending => CellView.pending,
        ShotResult.miss => CellView.miss,
        ShotResult.hit => CellView.hit,
        ShotResult.sunk => CellView.sunk,
      };
    }

    // ---- Meu tabuleiro: navios + tiros recebidos ----
    final theirShotByCell = {for (final s in theirShots) s.cellId: s};
    final receivedResolved =
        theirShots.where((s) => !s.isPending).map((s) => s.cellId).toSet();
    final myBoard = _myBoard;
    CellView myCell(int cellId) {
      final ship = myBoard?.shipAt(cellId);
      final shot = theirShotByCell[cellId];
      if (shot != null && shot.isPending) return CellView.pending;
      if (ship != null) {
        if (ship.isSunk(receivedResolved)) return CellView.sunk;
        if (receivedResolved.contains(cellId)) return CellView.hit;
        return CellView.ship;
      }
      return receivedResolved.contains(cellId) ? CellView.miss : CellView.water;
    }

    final enemySunkCount =
        myShots.where((s) => s.result == ShotResult.sunk).length;
    final enemyRemaining = fleet.length - enemySunkCount;
    final myRemaining = myBoard?.shipsRemaining(receivedResolved);

    final myTurn = room.turn == uid;
    final canShoot = myTurn && room.pendingShot == null && !_firing;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _TurnBanner(room: room, uid: uid, opponent: opponent),
          const SizedBox(height: 8),
          _LastShotMessage(shots: shots, uid: uid, opponent: opponent),
          const SizedBox(height: 12),
          _BoardHeader(
            title: 'Tabuleiro de $opponent',
            subtitle: 'Navios restantes: $enemyRemaining de ${fleet.length}',
          ),
          const SizedBox(height: 4),
          BoardGrid(
            cellAt: enemyCell,
            maxSize: 360,
            highlight: canShoot,
            onTap: (cell) => _fire(cell, myShotByCell.keys.toSet()),
          ),
          const SizedBox(height: 16),
          _BoardHeader(
            title: 'Seu tabuleiro',
            subtitle: myRemaining == null
                ? ''
                : 'Seus navios restantes: $myRemaining de ${fleet.length}',
          ),
          const SizedBox(height: 4),
          if (_boardError != null)
            Column(children: [
              Text(_boardError!, textAlign: TextAlign.center),
              TextButton(
                  onPressed: _loadMyBoard,
                  child: const Text('Tentar novamente')),
            ])
          else
            BoardGrid(cellAt: myCell, maxSize: 240),
          const SizedBox(height: 16),
          const BoardLegend(items: [
            CellView.ship,
            CellView.miss,
            CellView.hit,
            CellView.sunk,
            CellView.pending,
          ]),
          const SizedBox(height: 8),
          Text('Tiros disparados: ${myShots.length} • Recebidos: ${theirShots.length}',
              textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

/// Indicador grande de "Sua vez" ou "Vez do adversário".
class _TurnBanner extends StatelessWidget {
  final Room room;
  final String uid;
  final String opponent;
  const _TurnBanner(
      {required this.room, required this.uid, required this.opponent});

  @override
  Widget build(BuildContext context) {
    final myTurn = room.turn == uid;
    final pending = room.pendingShot != null;
    final String text;
    final Color color;
    final IconData icon;
    if (pending && myTurn) {
      text = 'Tiro disparado! Aguardando resposta...';
      color = Colors.amber.shade700;
      icon = Icons.hourglass_top;
    } else if (pending) {
      text = '$opponent atirou! Verificando...';
      color = Colors.amber.shade700;
      icon = Icons.hourglass_top;
    } else if (myTurn) {
      text = 'SUA VEZ: toque no tabuleiro de $opponent';
      color = Colors.green.shade700;
      icon = Icons.gps_fixed;
    } else {
      text = 'Vez de $opponent. Aguarde...';
      color = Colors.blueGrey.shade600;
      icon = Icons.schedule;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(children: [
        Icon(icon, color: Colors.white),
        const SizedBox(width: 12),
        Expanded(
          child: Text(text,
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16)),
        ),
      ]),
    );
  }
}

/// Mensagem com o resultado do último tiro resolvido.
class _LastShotMessage extends StatelessWidget {
  final List<Shot> shots;
  final String uid;
  final String opponent;
  const _LastShotMessage(
      {required this.shots, required this.uid, required this.opponent});

  @override
  Widget build(BuildContext context) {
    final resolved = shots.where((s) => !s.isPending).toList();
    if (resolved.isEmpty) {
      return const Text('A partida começou! Boa sorte.',
          textAlign: TextAlign.center);
    }
    final last = resolved.last;
    final where = cellLabel(last.cellId);
    final mine = last.by == uid;
    final String text;
    switch (last.result) {
      case ShotResult.miss:
        text = mine ? 'Você atirou em $where: Água!' : '$opponent atirou em $where: Água!';
      case ShotResult.hit:
        text = mine
            ? 'Você atirou em $where: Acertou!'
            : '$opponent acertou seu navio em $where!';
      case ShotResult.sunk:
        text = mine
            ? 'Você afundou um navio de ${last.sunkSize} casas!'
            : '$opponent afundou seu navio de ${last.sunkSize} casas!';
      case ShotResult.pending:
        text = '';
    }
    return Text(
      text,
      textAlign: TextAlign.center,
      style: Theme.of(context)
          .textTheme
          .titleMedium
          ?.copyWith(fontWeight: FontWeight.bold),
    );
  }
}

class _BoardHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  const _BoardHeader({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(child: Text(title, style: theme.textTheme.titleMedium)),
        Text(subtitle, style: theme.textTheme.bodySmall),
      ],
    );
  }
}
