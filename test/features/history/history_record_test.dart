import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_vision/features/history/models/history_record.dart';
import 'package:puzzle_vision/features/sudoku/models/sudoku_puzzle.dart';
import 'package:puzzle_vision/features/sudoku/services/sudoku_solver.dart';
import 'package:puzzle_vision/features/word_search/models/word_search_puzzle.dart';
import 'package:puzzle_vision/features/word_search/services/word_search_solver.dart';

void main() {
  test('round-trips Sudoku clues and solution through the saved record', () {
    final puzzle = SudokuPuzzle(
      grid: List<List<int?>>.generate(
        9,
        (row) => List<int?>.generate(9, (column) {
          if (row == column) return row + 1;
          return null;
        }),
      ),
      recognition: const [],
    );
    final result = SudokuSolver().solve(puzzle);
    final saved = HistoryRecord.fromSudoku(
      title: 'Sudoku',
      puzzle: puzzle,
      result: result,
    ).copyWith(originalImagePath: '/private/puzzlevision/images/sudoku.img');

    final restored = HistoryRecord.fromJson(saved.toJson());
    expect(restored.type, SavedPuzzleType.sudoku);
    expect(restored.toSudokuPuzzle().grid, puzzle.grid);
    expect(restored.solutionData!['grid'], result.solution);
    expect(
      restored.originalImagePath,
      '/private/puzzlevision/images/sudoku.img',
    );
  });

  test('round-trips rectangular Word Search data and paths', () {
    final puzzle = WordSearchPuzzle(
      grid: [
        ['C', 'A', 'T', 'X'],
        ['D', 'O', 'G', 'X'],
      ],
      words: const ['CAT', 'DOG'],
      recognition: const [],
    );
    final result = WordSearchSolver().solve(puzzle);
    final saved = HistoryRecord.fromWordSearch(
      title: 'Word Search',
      puzzle: puzzle,
      result: result,
    );

    final restored = HistoryRecord.fromJson(saved.toJson());
    expect(restored.type, SavedPuzzleType.wordSearch);
    expect(restored.toWordSearchPuzzle().grid, puzzle.grid);
    expect(restored.words, puzzle.words);
    expect(
      (restored.solutionData!['results'] as List).map(
        (entry) => (entry as Map)['word'],
      ),
      ['CAT', 'DOG'],
    );
  });

  test('rejects malformed saved grid data', () {
    expect(
      () => HistoryRecord.fromJson({
        'id': '1',
        'type': 'sudoku',
        'title': 'Broken',
        'createdAt': DateTime.now().toIso8601String(),
        'grid': [
          [10],
        ],
      }),
      throwsFormatException,
    );
  });
}
