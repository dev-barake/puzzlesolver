import 'word_search_detection.dart';

class WordSearchPuzzle {
  WordSearchPuzzle({
    required List<List<String>> grid,
    required List<String> words,
    required List<WordSearchCellDetection> recognition,
  })  : grid = List<List<String>>.unmodifiable(
          grid.map((row) => List<String>.unmodifiable(row)),
        ),
        words = List<String>.unmodifiable(words),
        recognition =
            List<WordSearchCellDetection>.unmodifiable(recognition);

  final List<List<String>> grid;
  final List<String> words;
  final List<WordSearchCellDetection> recognition;

  int get rows => grid.length;
  int get columns => grid.isEmpty ? 0 : grid.first.length;

  double get recognitionConfidence {
    if (recognition.isEmpty) return 0;
    return recognition.fold<double>(
          0,
          (total, cell) => total + cell.confidence,
        ) /
        recognition.length;
  }
}
