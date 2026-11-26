import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_vision/features/word_search/models/word_search_puzzle.dart';
import 'package:puzzle_vision/features/word_search/models/word_search_solution.dart';
import 'package:puzzle_vision/features/word_search/models/word_search_solve_result.dart';
import 'package:puzzle_vision/features/word_search/services/word_search_event_player.dart';
import 'package:puzzle_vision/features/word_search/services/word_search_solver.dart';
import 'package:puzzle_vision/features/word_search/services/word_search_validator.dart';

WordSearchPuzzle wordPuzzle(List<String> rows, List<String> words) =>
    WordSearchPuzzle(
      grid: rows.map((row) => row.split('')).toList(),
      words: words,
      recognition: const [],
    );

void main() {
  group('Word Search solver', () {
    test('finds words horizontally in a rectangular grid', () {
      final result = WordSearchSolver().solve(
        wordPuzzle(['CATX', 'XXXX', 'DOGX'], ['CAT', 'DOG']),
      );

      expect(result.status, WordSearchSolveStatus.allFound);
      expect(result.results.map((entry) => entry.isFound), everyElement(isTrue));
      expect(result.results.first.path!.direction,
          WordSearchDirection.leftToRight);
      expect(result.results.first.path!.start.row, 0);
      expect(result.results.last.path!.start.row, 2);
    });

    test('finds words in reverse and along diagonals', () {
      final reverse = WordSearchSolver().solve(
        wordPuzzle(['TACX'], ['CAT']),
      );
      expect(reverse.results.single.path!.direction,
          WordSearchDirection.rightToLeft);
      expect(reverse.results.single.path!.isReversed, isTrue);

      final diagonal = WordSearchSolver().solve(
        wordPuzzle(['CXX', 'XAX', 'XXT'], ['CAT']),
      );
      expect(diagonal.results.single.isFound, isTrue);
      expect(diagonal.results.single.path!.direction,
          WordSearchDirection.downRight);
      expect(
        WordSearchSolver().validatePath(
          [
            ['C', 'X', 'X'],
            ['X', 'A', 'X'],
            ['X', 'X', 'T'],
          ],
          diagonal.results.single.path!,
        ),
        isTrue,
      );
    });

    test('finds vertical and upward diagonal paths', () {
      final vertical = WordSearchSolver().solve(
        wordPuzzle(['CXX', 'AXX', 'TXX'], ['CAT']),
      );
      expect(vertical.results.single.path!.direction,
          WordSearchDirection.topToBottom);

      final upward = WordSearchSolver().solve(
        wordPuzzle(['XXT', 'XAX', 'CXX'], ['CAT']),
      );
      expect(upward.results.single.path!.direction,
          WordSearchDirection.upRight);
      expect(upward.results.single.path!.isReversed, isTrue);
    });

    test('marks missing words and chooses the first row-major occurrence', () {
      final puzzle = wordPuzzle(['CATCAT'], ['CAT', 'MISSING']);
      final result = WordSearchSolver().solve(puzzle);

      expect(result.status, WordSearchSolveStatus.someMissing);
      expect(result.results.first.isFound, isTrue);
      expect(result.results.first.path!.start.column, 0);
      expect(result.results.last.status, WordSearchWordStatus.missing);
    });

    test('rejects ragged grids and invalid letters', () {
      final validator = WordSearchValidator();
      final ragged = WordSearchPuzzle(
        grid: [
          ['A', 'B'],
          ['C'],
        ],
        words: const ['AB'],
        recognition: const [],
      );
      expect(
        validator.validate(ragged).map((issue) => issue.type),
        contains(WordSearchValidationIssueType.raggedGrid),
      );

      final invalidCell = wordPuzzle(['A1'], ['AB']);
      expect(
        validator.validate(invalidCell).map((issue) => issue.type),
        contains(WordSearchValidationIssueType.invalidLetter),
      );
    });

    test('records an ordered trace and supports trace-disabled solving', () {
      final puzzle = wordPuzzle(['CATX'], ['CAT']);
      final result = WordSearchSolver().solve(puzzle);
      expect(
        result.events.map((event) => event.index),
        List<int>.generate(result.events.length, (index) => index),
      );

      final withoutEvents = WordSearchSolver(recordEvents: false).solve(puzzle);
      expect(withoutEvents.results.single.isFound, isTrue);
      expect(withoutEvents.events, isEmpty);
    });
  });

  group('Word Search event playback', () {
    test('reconstructs found-word state across seek and restart', () {
      final result = WordSearchSolver().solve(
        wordPuzzle(['CATX', 'XXXX'], ['CAT']),
      );
      final player = WordSearchEventPlayer(
        result: result,
        checkpointInterval: 2,
      );

      while (!player.isComplete) {
        expect(player.stepForward(), isNotNull);
      }
      expect(player.wordStatuses[0], WordSearchWordStatus.found);
      expect(player.foundPaths[0]!.word, 'CAT');

      player.seek(0);
      expect(player.wordStatuses, isEmpty);
      player.seek(result.events.length - 1);
      expect(player.wordStatuses[0], WordSearchWordStatus.found);

      player.restart();
      expect(player.currentIndex, -1);
      expect(player.wordStatuses, isEmpty);
      expect(player.stepBackward(), isNull);
    });
  });
}
