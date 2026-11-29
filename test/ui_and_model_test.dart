import 'package:batalha_naval/core/constants.dart';
import 'package:batalha_naval/data/room_model.dart';
import 'package:batalha_naval/domain/shot_result.dart';
import 'package:batalha_naval/ui/widgets/board_grid.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Room / Shot', () {
    final room = Room.fromMap('K7QXM', {
      'status': 'playing',
      'hostUid': 'h',
      'hostName': 'Ana',
      'guestUid': 'g',
      'guestName': 'Bia',
      'hostReady': true,
      'guestReady': false,
      'turn': 'h',
    });

    test('lê os campos e identifica os papéis', () {
      expect(room.status, RoomStatus.playing);
      expect(room.isHost('h'), isTrue);
      expect(room.isMember('g'), isTrue);
      expect(room.isMember('x'), isFalse);
      expect(room.opponentUid('h'), 'g');
      expect(room.opponentName('g'), 'Ana');
      expect(room.opponentReady('h'), isFalse);
    });

    test('status desconhecido vira abandoned', () {
      final r = Room.fromMap('X', {'status': '???', 'hostUid': 'h'});
      expect(r.status, RoomStatus.abandoned);
    });

    test('Shot: id determinístico e resultado', () {
      expect(Shot.makeId('abc', 7), 'abc_7');
      final shot = Shot.fromMap('abc_7', {
        'by': 'abc',
        'row': 1,
        'col': 1,
        'result': 'sunk',
        'sunkSize': 2,
        'sunkCells': [7, 8],
      });
      expect(shot.cellId, 7);
      expect(shot.result, ShotResult.sunk);
      expect(shot.sunkCells, [7, 8]);
      expect(shot.isPending, isFalse);
    });
  });

  testWidgets('BoardGrid desenha a grade e informa a célula tocada',
      (tester) async {
    int? tapped;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: BoardGrid(
          cellAt: (id) => id == 0 ? CellView.hit : CellView.water,
          onTap: (id) => tapped = id,
        ),
      ),
    ));
    expect(find.byType(InkWell), findsNWidgets(boardSize * boardSize));
    expect(find.byIcon(Icons.close), findsOneWidget); // célula de acerto
    await tester.tap(find.byType(InkWell).at(cellIdOf(2, 3)));
    expect(tapped, cellIdOf(2, 3));
  });
}
