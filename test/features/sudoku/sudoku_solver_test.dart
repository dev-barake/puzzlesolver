import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_vision/features/sudoku/models/sudoku_puzzle.dart';
import 'package:puzzle_vision/features/sudoku/models/sudoku_solve_event.dart';
import 'package:puzzle_vision/features/sudoku/models/sudoku_solve_result.dart';
import 'package:puzzle_vision/features/sudoku/services/sudoku_event_player.dart';
import 'package:puzzle_vision/features/sudoku/services/sudoku_solver.dart';
import 'package:puzzle_vision/features/sudoku/services/sudoku_validator.dart';

SudokuPuzzle puzzleFromRows(List<String> rows) => SudokuPuzzle(
      grid: rows
          .map(
            (row) => row
                .split('')
                .map((cell) => cell == '0' ? null : int.parse(cell))
                .toList(),
          )
          .toList(),
      recognition: const [],
    );

void main() {
  const puzzleRows = [
    '530070000',
    '600195000',
    '098000060',
    '800060003',
    '400803001',
    '700020006',
    '060000280',
    '000419005',
    '000080079',
  ];
  const solutionRows = [
    '534678912',
    '672195348',
    '198342567',
    '859761423',
    '426853791',
    '713924856',
    '961537284',
    '287419635',
    '345286179',
  ];

  group('Sudoku solver', () {
    test('solves a valid puzzle and preserves every clue', () {
      final puzzle = puzzleFromRows(puzzleRows);
      final result = SudokuSolver().solve(puzzle);

      expect(result.status, SudokuSolveStatus.uniqueSolution);
      expect(
        result.solution!.map((row) => row.join()).toList(),
        solutionRows,
      );
      expect(
        SudokuValidator().isSolvedGrid(
          result.solution!
              .map((row) => row.map<int?>((value) => value).toList())
              .toList(),
          clues: puzzle.grid,
        ),
        isTrue,
      );
    });

    test('rejects duplicate clues before searching', () {
      final rows = List<String>.from(puzzleRows);
      rows[0] = '550070000';

      final result = SudokuSolver().solve(puzzleFromRows(rows));

      expect(result.status, SudokuSolveStatus.invalidPuzzle);
      expect(result.exploredNodes, 0);
      expect(result.validation.isValid, isFalse);
    });

    test('recognizes multiple solutions and bounds the search', () {
      final result = SudokuSolver(recordEvents: false).solve(
        puzzleFromRows(List<String>.filled(9, '000000000')),
      );

      expect(result.status, SudokuSolveStatus.multipleSolutions);
      expect(result.solutionsFound, 2);
      expect(result.solution, isNotNull);
    });

    test('handles a valid but unsolvable clue arrangement', () {
      final rows = List<String>.from(puzzleRows);
      // This locally valid clue conflicts with the remaining puzzle constraints.
      rows[0] = '531070000';

      final result = SudokuSolver(recordEvents: false).solve(
        puzzleFromRows(rows),
      );

      expect(result.status, SudokuSolveStatus.unsolvable);
      expect(result.solution, isNull);
    });

    test('generates candidates respecting row, column, and box', () {
      final grid = puzzleFromRows(puzzleRows).grid;
      final candidates = SudokuValidator().candidatesFor(grid, 0, 2);

      expect(candidates, {1, 2, 4, 7});
      expect(SudokuValidator().candidatesFor(grid, -1, 0), isEmpty);
    });

    test('can solve without recording an event trace', () {
      final result = SudokuSolver(recordEvents: false).solve(
        puzzleFromRows(puzzleRows),
      );

      expect(result.status, SudokuSolveStatus.uniqueSolution);
      expect(result.events, isEmpty);
      expect(result.eventsTruncated, isFalse);
    });

    test('truncates the event trace at its configured limit', () {
      final result = SudokuSolver(maxRecordedEvents: 1).solve(
        puzzleFromRows(puzzleRows),
      );

      expect(result.events, hasLength(1));
      expect(result.eventsTruncated, isTrue);
    });
  });

  group('Sudoku event playback', () {
    test('supports forward, backward, seek, restart, and completion', () {
      final puzzle = puzzleFromRows(puzzleRows);
      final result = SudokuSolver().solve(puzzle);
      final player = SudokuEventPlayer(
        puzzle: puzzle,
        result: result,
        checkpointInterval: 2,
      );

      expect(player.stepBackward(), isNull);
      expect(player.stepForward(), isNotNull);
      final afterFirst = player.currentValues;
      player.stepForward();
      player.stepBackward();
      expect(player.currentValues, afterFirst);

      player.seek(result.events.length - 1);
      expect(player.isComplete, isTrue);
      expect(
        player.displayedValues,
        orderedEquals(result.solution!.expand((row) => row)),
      );

      player.restart();
      expect(player.currentIndex, -1);
      expect(player.currentValues, hasLength(81));
      expect(player.currentValues[0], 5);
      expect(player.isComplete, isFalse);
    });

    test('solver event indices remain ordered and contiguous', () {
      final result = SudokuSolver().solve(puzzleFromRows(puzzleRows));
      expect(
        result.events.map((event) => event.index),
        List<int>.generate(result.events.length, (index) => index),
      );
      expect(
        result.events.any(
          (event) => event.type == SudokuSolveEventType.solutionFound,
        ),
        isTrue,
      );
    });
  });
}
