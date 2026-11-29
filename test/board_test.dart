import 'dart:math';

import 'package:batalha_naval/core/constants.dart';
import 'package:batalha_naval/domain/board.dart';
import 'package:batalha_naval/domain/ship.dart';
import 'package:batalha_naval/domain/shot_result.dart';
import 'package:flutter_test/flutter_test.dart';

/// Tabuleiro fixo usado nos testes:
///   navio de 3 na linha 0 (células 0, 1, 2)
///   navio de 2 vertical na coluna 5 (células 5 e 11)
///   navio de 2 na linha 3 (células 18 e 19)
Board fixedBoard() => Board([
      Ship.place(size: 3, row: 0, col: 0, horizontal: true),
      Ship.place(size: 2, row: 0, col: 5, horizontal: false),
      Ship.place(size: 2, row: 3, col: 0, horizontal: true),
    ]);

void main() {
  group('Posicionamento', () {
    test('tabuleiro fixo é válido', () {
      expect(Board.validate(fixedBoard().ships), isTrue);
    });

    test('Board.random gera posicionamento válido (100 sorteios)', () {
      final rng = Random(42);
      for (var i = 0; i < 100; i++) {
        final board = Board.random(rng: rng);
        expect(Board.validate(board.ships), isTrue);
        final cells = board.ships.expand((s) => s.cells).toList();
        expect(cells.length, fleet.reduce((a, b) => a + b));
      }
    });

    test('sobreposição é rejeitada', () {
      final ships = [
        Ship.place(size: 3, row: 0, col: 0, horizontal: true),
        Ship.place(size: 2, row: 0, col: 1, horizontal: false), // usa a célula 1
        Ship.place(size: 2, row: 3, col: 0, horizontal: true),
      ];
      expect(Board.validate(ships), isFalse);
    });

    test('navio fora do tabuleiro é rejeitado', () {
      final ships = [
        Ship.place(size: 3, row: 0, col: 4, horizontal: true), // "vaza" a linha
        Ship.place(size: 2, row: 2, col: 0, horizontal: false),
        Ship.place(size: 2, row: 5, col: 0, horizontal: false), // passa do fim
      ];
      expect(Board.validate(ships), isFalse);
    });

    test('frota diferente da definida é rejeitada', () {
      final ships = [
        Ship.place(size: 3, row: 0, col: 0, horizontal: true),
        Ship.place(size: 2, row: 2, col: 0, horizontal: true),
      ];
      expect(Board.validate(ships), isFalse);
    });

    test('navio torto (não contínuo) é rejeitado', () {
      final ships = [
        const Ship(size: 3, cells: [0, 1, 7]),
        Ship.place(size: 2, row: 3, col: 0, horizontal: true),
        Ship.place(size: 2, row: 5, col: 0, horizontal: true),
      ];
      expect(Board.validate(ships), isFalse);
    });
  });

  group('Tiros', () {
    test('tiro na água', () {
      final out = fixedBoard().resolveShot(cellIdOf(5, 5), []);
      expect(out.result, ShotResult.miss);
      expect(out.gameOver, isFalse);
    });

    test('acerto sem afundar', () {
      final out = fixedBoard().resolveShot(0, []);
      expect(out.result, ShotResult.hit);
      expect(out.sunkSize, isNull);
    });

    test('afundar um navio', () {
      final out = fixedBoard().resolveShot(11, [5]);
      expect(out.result, ShotResult.sunk);
      expect(out.sunkSize, 2);
      expect(out.sunkCells, containsAll([5, 11]));
      expect(out.gameOver, isFalse);
    });

    test('repetir tiro na mesma célula não causa novo dano', () {
      final out = fixedBoard().resolveShot(0, [0]);
      expect(out.result, ShotResult.miss);
      expect(out.repeated, isTrue);
    });

    test('fim de jogo ao afundar o último navio', () {
      final board = fixedBoard();
      final previous = [0, 1, 2, 5, 11, 18];
      expect(board.allSunk(previous), isFalse);
      expect(board.shipsRemaining(previous), 1);
      final out = board.resolveShot(19, previous);
      expect(out.result, ShotResult.sunk);
      expect(out.gameOver, isTrue);
      expect(board.allSunk([...previous, 19]), isTrue);
      expect(board.shipsRemaining([...previous, 19]), 0);
    });
  });

  group('Serialização', () {
    test('toMap/fromMap preserva o tabuleiro', () {
      final board = fixedBoard();
      final copy = Board.fromMap(board.toMap());
      expect(copy.ships.length, board.ships.length);
      for (var i = 0; i < board.ships.length; i++) {
        expect(copy.ships[i].size, board.ships[i].size);
        expect(copy.ships[i].cells, board.ships[i].cells);
      }
    });
  });

  test('cellLabel gera coordenada legível', () {
    expect(cellLabel(0), 'A1');
    expect(cellLabel(cellIdOf(1, 3)), 'B4');
  });
}
