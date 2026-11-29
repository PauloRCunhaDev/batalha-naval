import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../data/room_model.dart';
import '../data/room_service.dart';
import '../data/services.dart';
import '../domain/board.dart';
import 'widgets/board_grid.dart';

/// Posicionamento da frota: botão "Aleatório" sorteia de novo e "Pronto"
/// salva o tabuleiro (documento privado) e avisa que o jogador está pronto.
class PlacementView extends StatefulWidget {
  final Room room;
  final String uid;
  const PlacementView({super.key, required this.room, required this.uid});

  @override
  State<PlacementView> createState() => _PlacementViewState();
}

class _PlacementViewState extends State<PlacementView> {
  Board _board = Board.random();
  bool _sending = false;

  Future<void> _confirm() async {
    setState(() => _sending = true);
    try {
      await roomService.setReady(widget.room.code, _board);
    } on RoomException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  CellView _cellAt(int cellId) =>
      _board.shipAt(cellId) != null ? CellView.ship : CellView.water;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final room = widget.room;
    final iAmReady = room.isReady(widget.uid);
    final opponentReady = room.opponentReady(widget.uid);
    final opponent = room.opponentName(widget.uid);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${room.myName(widget.uid)} x $opponent',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            iAmReady
                ? 'Seus navios estão posicionados.'
                : 'Posicione seus navios. Frota: 1 navio de 3 casas e '
                    '${fleet.length - 1} navios de 2 casas.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          if (!iAmReady) BoardGrid(cellAt: _cellAt, maxSize: 340),
          if (iAmReady) ...[
            const SizedBox(height: 24),
            const Center(child: CircularProgressIndicator()),
            const SizedBox(height: 16),
            Text('Pronto! Aguardando $opponent posicionar os navios...',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium),
          ],
          const SizedBox(height: 16),
          Chip(
            avatar: Icon(
              opponentReady ? Icons.check_circle : Icons.hourglass_empty,
              color: opponentReady ? Colors.green : Colors.orange,
            ),
            label: Text(opponentReady
                ? '$opponent está pronto'
                : '$opponent está posicionando...'),
          ),
          const SizedBox(height: 16),
          if (!iAmReady)
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _sending
                      ? null
                      : () => setState(() => _board = Board.random()),
                  icon: const Icon(Icons.shuffle),
                  label: const Text('Aleatório'),
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(52)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _sending ? null : _confirm,
                  icon: _sending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.check),
                  label: const Text('Pronto'),
                  style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52)),
                ),
              ),
            ]),
        ],
      ),
    );
  }
}
