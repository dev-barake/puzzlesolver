import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/sudoku_puzzle.dart';
import '../models/sudoku_sample.dart';
import '../models/sudoku_solve_result.dart';
import 'sudoku_solver.dart';

class SudokuSampleGenerator {
  static Future<List<SudokuSample>> generate({int? seed}) async {
    final generatedGrids = await compute(
      _generateSampleGrids,
      seed ?? DateTime.now().microsecondsSinceEpoch,
    );
    final difficulties = SudokuDifficulty.values;
    return List<SudokuSample>.unmodifiable(
      List.generate(difficulties.length, (index) {
        return SudokuSample(
          title: switch (difficulties[index]) {
            SudokuDifficulty.easy => 'Quick warm-up',
            SudokuDifficulty.medium => 'Classic challenge',
            SudokuDifficulty.hard => 'Brain teaser',
          },
          difficulty: difficulties[index],
          puzzle: SudokuPuzzle(
            grid: generatedGrids[index]
                .map((row) => List<int?>.from(row))
                .toList(),
            recognition: const [],
          ),
        );
      }),
    );
  }
}

List<List<List<int?>>> _generateSampleGrids(int seed) {
  final random = Random(seed);
  final digitOrder = List<int>.generate(9, (index) => index + 1)
    ..shuffle(random);
  final rowOrder = _shuffledBands(random);
  final columnOrder = _shuffledBands(random);
  final solution = List<List<int>>.generate(
    9,
    (row) => List<int>.generate(
      9,
      (column) {
        final pattern = (rowOrder[row] * 3 +
                rowOrder[row] ~/ 3 +
                columnOrder[column]) %
            9;
        return digitOrder[pattern];
      },
    ),
  );
  final solver = SudokuSolver(recordEvents: false);
  final samples = <List<List<int?>>>[];

  for (final difficulty in SudokuDifficulty.values) {
    final puzzle = solution
        .map<List<int?>>((row) => row.map<int?>((value) => value).toList())
        .toList();
    final removalOrder = List<int>.generate(81, (index) => index)
      ..shuffle(random);

    for (final index in removalOrder) {
      if (puzzle.fold<int>(
            0,
            (count, row) => count + row.whereType<int>().length,
          ) <=
          difficulty.targetClues) {
        break;
      }
      final row = index ~/ 9;
      final column = index % 9;
      final original = puzzle[row][column];
      puzzle[row][column] = null;
      final result = solver.solve(
        SudokuPuzzle(grid: puzzle, recognition: const []),
      );
      if (result.status != SudokuSolveStatus.uniqueSolution) {
        puzzle[row][column] = original;
      }
    }

    samples.add(puzzle);
  }
  return samples;
}

List<int> _shuffledBands(Random random) {
  final bands = List<int>.generate(3, (index) => index)..shuffle(random);
  return [
    for (final band in bands)
      for (final row in (List<int>.generate(3, (index) => index)..shuffle(random)))
        band * 3 + row,
  ];
}
