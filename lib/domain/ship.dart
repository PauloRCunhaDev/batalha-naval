import '../core/constants.dart' as c;

/// Um navio: seu tamanho e as células que ocupa (ids de 0 a boardSize²-1).
class Ship {
  final int size;
  final List<int> cells;

  const Ship({required this.size, required this.cells});

  /// Cria um navio a partir da célula inicial (linha, coluna) e da direção.
  /// Não valida limites; use [Board.validate] para isso.
  factory Ship.place({
    required int size,
    required int row,
    required int col,
    required bool horizontal,
    int boardSize = c.boardSize,
  }) {
    final cells = <int>[
      for (var i = 0; i < size; i++)
        horizontal
            ? row * boardSize + (col + i)
            : (row + i) * boardSize + col,
    ];
    return Ship(size: size, cells: cells);
  }

  /// O navio ocupa a célula [cellId]?
  bool occupies(int cellId) => cells.contains(cellId);

  /// O navio está afundado considerando as células já atingidas?
  bool isSunk(Set<int> shotCells) => cells.every(shotCells.contains);

  Map<String, dynamic> toMap() => {'size': size, 'cells': cells};

  factory Ship.fromMap(Map<String, dynamic> map) {
    return Ship(
      size: (map['size'] as num).toInt(),
      cells: (map['cells'] as List).map((e) => (e as num).toInt()).toList(),
    );
  }
}
