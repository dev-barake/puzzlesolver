import 'sudoku_detection.dart';

class SudokuPuzzle {
  SudokuPuzzle({
    required List<List<int?>> grid,
    required List<SudokuCellRecognition> recognition,
  })  : grid = List<List<int?>>.unmodifiable(
          grid.map((row) => List<int?>.unmodifiable(row)),
        ),
        recognition = List<SudokuCellRecognition>.unmodifiable(recognition);

  final List<List<int?>> grid;
  final List<SudokuCellRecognition> recognition;

  int get clueCount =>
      grid.fold(0, (count, row) => count + row.whereType<int>().length);

  double get recognitionConfidence {
    final recognized = recognition.where((cell) => cell.candidate != null);
    if (recognized.isEmpty) return 0;
    return recognized.fold<double>(
          0,
          (total, cell) => total + cell.confidence,
        ) /
        recognized.length;
  }
}
