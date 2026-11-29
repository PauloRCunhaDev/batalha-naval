import 'package:flutter/material.dart';

import '../data/room_model.dart';

/// Tela de resultado: "Você venceu!" ou "Você perdeu!".
class ResultView extends StatelessWidget {
  final Room room;
  final String uid;
  final VoidCallback onHome;

  const ResultView({
    super.key,
    required this.room,
    required this.uid,
    required this.onHome,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final won = room.winnerUid == uid;
    final winnerName =
        won ? room.myName(uid) : room.opponentName(uid);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              won ? Icons.emoji_events : Icons.sentiment_dissatisfied,
              size: 120,
              color: won ? Colors.amber.shade600 : Colors.blueGrey,
            ),
            const SizedBox(height: 16),
            Text(
              won ? 'Você venceu!' : 'Você perdeu!',
              style: theme.textTheme.displaySmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: won ? Colors.green.shade700 : Colors.red.shade700,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '$winnerName afundou toda a frota adversária.',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 32),
            FilledButton.icon(
              onPressed: onHome,
              icon: const Icon(Icons.home),
              label: const Text('Voltar ao início'),
              style: FilledButton.styleFrom(minimumSize: const Size(220, 52)),
            ),
          ],
        ),
      ),
    );
  }
}
