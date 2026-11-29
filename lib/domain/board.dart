import 'dart:math';

import '../core/constants.dart' as c;
import 'ship.dart';
import 'shot_result.dart';

/// Tabuleiro de um jogador: a lista de navios posicionados.
///
/// Lógica 100% em Dart puro (sem Firebase), por isso é fácil de testar.
class Board {
  final List<Ship> ships;
  final int size;

  Board(this.ships, {this.size = c.boardSize});

  /// Posiciona a frota aleatoriamente, sem sobreposição e dentro do tabuleiro.
  factory Board.random({
    Random? rng,
    int size = c.boardSize,
    List<int> fleetSizes = c.fleet,
  }) {
    final random = rng ?? Random();
    // Tenta várias vezes; com tabuleiro 6x6 e 7 células sempre encontra.
    for (var attempt = 0; attempt < 1000; attempt++) {
      final ships = <Ship>[];
      final used = <int>{};
      var ok = true;
      for (final shipSize in fleetSizes) {
        Ship? placed;
        for (var tries = 0; tries < 100 && placed == null; tries++) {
          final horizontal = random.nextBool();
          final maxRow = horizontal ? size : size - shipSize + 1;
          final maxCol = horizontal ? size - shipSize + 1 : size;
          final candidate = Ship.place(
            size: shipSize,
            row: random.nextInt(maxRow),
            col: random.nextInt(maxCol),
            horizontal: horizontal,
            boardSize: size,
          );
          if (candidate.cells.every((cell) => !used.contains(cell))) {
            placed = candidate;
          }
        }
        if (placed == null) {
          ok = false;
          break;
        }
        ships.add(placed);
        used.addAll(placed.cells);
      }
      if (ok) return Board(ships, size: size);
    }
    throw StateError('Não foi possível posicionar a frota.');
  }

  /// Verifica se a lista de navios é válida:
  /// - a frota corresponde a [fleetSizes];
  /// - cada navio é reto, contínuo e está dentro do tabuleiro;
  /// - nenhum navio se sobrepõe a outro.
  static bool validate(
    List<Ship> ships, {
    int size = c.boardSize,
    List<int> fleetSizes = c.fleet,
  }) {
    final expected = [...fleetSizes]..sort();
    final actual = ships.map((s) => s.size).toList()..sort();
    if (expected.length != actual.length) return false;
    for (var i = 0; i < expected.length; i++) {
      if (expected[i] != actual[i]) return false;
    }

    final used = <int>{};
    for (final ship in ships) {
      if (ship.cells.length != ship.size) return false;
      if (ship.cells.any((cell) => cell < 0 || cell >= size * size)) {
        return false;
      }
      if (!_isStraightLine(ship.cells, size)) return false;
      for (final cell in ship.cells) {
        if (!used.add(cell)) return false; // sobreposição
      }
    }
    return true;
  }

  /// As células formam uma linha reta e contínua (horizontal ou vertical)?
  static bool _isStraightLine(List<int> cells, int size) {
    if (cells.length <= 1) return true;
    final rows = cells.map((cell) => cell ~/ size).toList();
    final cols = cells.map((cell) => cell % size).toList();
    final sameRow = rows.toSet().length == 1;
    final sameCol = cols.toSet().length == 1;
    if (!sameRow && !sameCol) return false;
    final line = (sameRow ? cols : rows)..sort();
    for (var i = 1; i < line.length; i++) {
      if (line[i] != line[i - 1] + 1) return false;
    }
    return true;
  }

  /// Navio que ocupa a célula, ou null se for água.
  Ship? shipAt(int cellId) {
    for (final ship in ships) {
      if (ship.occupies(cellId)) return ship;
    }
    return null;
  }

  /// Resolve um tiro na célula [cellId], considerando as células já
  /// atingidas antes ([previousShots]).
  ///
  /// Tiro repetido não causa novo dano: é tratado como água e marcado
  /// com `repeated = true`.
  ShotOutcome resolveShot(int cellId, Iterable<int> previousShots) {
    final before = previousShots.toSet();
    if (before.contains(cellId)) {
      return const ShotOutcome(result: ShotResult.miss, repeated: true);
    }
    final ship = shipAt(cellId);
    if (ship == null) {
      return const ShotOutcome(result: ShotResult.miss);
    }
    final after = {...before, cellId};
    final gameOver = allSunk(after);
    if (ship.isSunk(after)) {
      return ShotOutcome(
        result: ShotResult.sunk,
        sunkSize: ship.size,
        sunkCells: List.of(ship.cells),
        gameOver: gameOver,
      );
    }
    return ShotOutcome(result: ShotResult.hit, gameOver: gameOver);
  }

  /// Todos os navios foram afundados?
  bool allSunk(Iterable<int> shots) {
    final set = shots.toSet();
    return ships.every((ship) => ship.isSunk(set));
  }

  /// Quantos navios ainda não foram afundados.
  int shipsRemaining(Iterable<int> shots) {
    final set = shots.toSet();
    return ships.where((ship) => !ship.isSunk(set)).length;
  }

  Map<String, dynamic> toMap() => {
        'ships': ships.map((s) => s.toMap()).toList(),
      };

  factory Board.fromMap(Map<String, dynamic> map) {
    final list = (map['ships'] as List? ?? const [])
        .map((e) => Ship.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    return Board(list);
  }
}
