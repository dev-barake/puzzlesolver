import 'sudoku_puzzle.dart';

enum SudokuDifficulty {
  easy('Easy', 43),
  medium('Medium', 35),
  hard('Hard', 29);

  const SudokuDifficulty(this.label, this.targetClues);

  final String label;
  final int targetClues;
}

class SudokuSample {
  const SudokuSample({
    required this.title,
    required this.difficulty,
    required this.puzzle,
  });

  final String title;
  final SudokuDifficulty difficulty;
  final SudokuPuzzle puzzle;
}
