import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/room_model.dart';

/// Lobby: mostra o código da sala em destaque e aguarda o adversário.
/// Quando o convidado entra, o status muda para `placing` e a RoomScreen
/// avança sozinha para o posicionamento.
class LobbyView extends StatelessWidget {
  final Room room;
  const LobbyView({super.key, required this.room});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Código da sala', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(16),
              ),
              child: SelectableText(
                room.code,
                style: theme.textTheme.displayMedium?.copyWith(
                  letterSpacing: 10,
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: room.code));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Código copiado!')),
                  );
                }
              },
              icon: const Icon(Icons.copy),
              label: const Text('Copiar código'),
            ),
            const SizedBox(height: 32),
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text('Aguardando adversário...', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            const Text(
              'Peça para o outro jogador tocar em "Entrar com código" '
              'e digitar o código acima.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
