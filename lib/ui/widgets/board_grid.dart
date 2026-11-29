import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/constants.dart';

/// Como uma célula deve ser desenhada.
enum CellView { water, ship, pending, miss, hit, sunk }

/// Grade do tabuleiro com coordenadas (linhas A-F, colunas 1-6).
class BoardGrid extends StatelessWidget {
  /// Diz como desenhar cada célula (pelo id).
  final CellView Function(int cellId) cellAt;

  /// Toque em uma célula (null = tabuleiro só para visualização).
  final void Function(int cellId)? onTap;

  /// Tamanho máximo do tabuleiro em pixels.
  final double maxSize;

  /// Destaca o tabuleiro (borda colorida) quando é possível tocar.
  final bool highlight;

  const BoardGrid({
    super.key,
    required this.cellAt,
    this.onTap,
    this.maxSize = 360,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(builder: (context, constraints) {
      final side = min(constraints.maxWidth, maxSize);
      final unit = side / (boardSize + 1);
      final labelStyle = TextStyle(
        fontSize: unit * 0.35,
        fontWeight: FontWeight.bold,
        color: scheme.onSurfaceVariant,
      );
      return Center(
        child: Container(
          width: side,
          height: side,
          decoration: BoxDecoration(
            border: Border.all(
              color: highlight ? Colors.green : Colors.transparent,
              width: 3,
            ),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            children: [
              // Cabeçalho com os números das colunas.
              Row(children: [
                SizedBox(width: unit - 2, height: unit - 2),
                for (var c = 0; c < boardSize; c++)
                  SizedBox(
                    width: unit - 1,
                    height: unit - 2,
                    child: Center(child: Text('${c + 1}', style: labelStyle)),
                  ),
              ]),
              for (var r = 0; r < boardSize; r++)
                Row(children: [
                  SizedBox(
                    width: unit - 2,
                    height: unit - 1,
                    child: Center(
                      child: Text(String.fromCharCode(65 + r),
                          style: labelStyle),
                    ),
                  ),
                  for (var c = 0; c < boardSize; c++)
                    _Cell(
                      size: unit - 1,
                      view: cellAt(cellIdOf(r, c)),
                      onTap: onTap == null
                          ? null
                          : () => onTap!(cellIdOf(r, c)),
                    ),
                ]),
            ],
          ),
        ),
      );
    });
  }
}

class _Cell extends StatelessWidget {
  final double size;
  final CellView view;
  final VoidCallback? onTap;

  const _Cell({required this.size, required this.view, this.onTap});

  @override
  Widget build(BuildContext context) {
    final style = cellStyle(view);
    return Padding(
      padding: const EdgeInsets.all(1),
      child: Material(
        color: style.color,
        borderRadius: BorderRadius.circular(4),
        child: InkWell(
          borderRadius: BorderRadius.circular(4),
          onTap: onTap,
          child: SizedBox(
            width: size - 2,
            height: size - 2,
            child: style.icon == null
                ? null
                : Icon(style.icon, size: size * 0.55, color: style.iconColor),
          ),
        ),
      ),
    );
  }
}

/// Cores e ícones de cada tipo de célula (usado também na legenda).
({Color color, IconData? icon, Color iconColor, String label}) cellStyle(
    CellView view) {
  switch (view) {
    case CellView.water:
      return (
        color: const Color(0xFFBFDBFE),
        icon: null,
        iconColor: Colors.transparent,
        label: 'Água (não atingida)',
      );
    case CellView.ship:
      return (
        color: const Color(0xFF64748B),
        icon: null,
        iconColor: Colors.transparent,
        label: 'Seu navio',
      );
    case CellView.pending:
      return (
        color: const Color(0xFFFDE68A),
        icon: Icons.hourglass_top,
        iconColor: const Color(0xFF92400E),
        label: 'Tiro aguardando resposta',
      );
    case CellView.miss:
      return (
        color: const Color(0xFF60A5FA),
        icon: Icons.water_drop,
        iconColor: Colors.white,
        label: 'Água (tiro errado)',
      );
    case CellView.hit:
      return (
        color: const Color(0xFFDC2626),
        icon: Icons.close,
        iconColor: Colors.white,
        label: 'Acerto',
      );
    case CellView.sunk:
      return (
        color: const Color(0xFF1F2937),
        icon: Icons.local_fire_department,
        iconColor: const Color(0xFFF97316),
        label: 'Navio afundado',
      );
  }
}

/// Legenda das cores.
class BoardLegend extends StatelessWidget {
  final List<CellView> items;
  const BoardLegend({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 6,
      alignment: WrapAlignment.center,
      children: [
        for (final item in items)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                color: cellStyle(item).color,
                borderRadius: BorderRadius.circular(3),
              ),
              child: cellStyle(item).icon == null
                  ? null
                  : Icon(cellStyle(item).icon,
                      size: 12, color: cellStyle(item).iconColor),
            ),
            const SizedBox(width: 4),
            Text(cellStyle(item).label,
                style: Theme.of(context).textTheme.bodySmall),
          ]),
      ],
    );
  }
}
