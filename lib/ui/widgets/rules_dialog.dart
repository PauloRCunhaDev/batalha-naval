import 'package:flutter/material.dart';

/// Diálogo "Como jogar" com as regras resumidas.
Future<void> showRulesDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Como jogar'),
      content: const SingleChildScrollView(
        child: Text(
          '• Cada jogador tem um tabuleiro 6x6 com 3 navios: '
          'um de 3 casas e dois de 2 casas.\n\n'
          '• Um jogador cria a sala e passa o código; o outro entra com o código.\n\n'
          '• Antes de começar, cada um posiciona seus navios '
          '(toque em "Aleatório" para sortear) e confirma em "Pronto". '
          'O adversário não vê onde estão seus navios.\n\n'
          '• Quem criou a sala começa. Na sua vez, toque em uma célula '
          'do tabuleiro inimigo.\n\n'
          '• Resultado do tiro: Água, Acertou ou Afundou. '
          'A vez SEMPRE passa para o outro jogador.\n\n'
          '• Vence quem afundar todos os navios do adversário primeiro.\n\n'
          '• Se alguém sair, a partida é encerrada.',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Entendi'),
        ),
      ],
    ),
  );
}
