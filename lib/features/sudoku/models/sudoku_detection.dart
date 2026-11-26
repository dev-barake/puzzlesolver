class SudokuCellRecognition {
  const SudokuCellRecognition({
    required this.row,
    required this.column,
    required this.value,
    required this.candidate,
    required this.confidence,
    required this.isUncertain,
    required this.bounds,
  });

  final int row;
  final int column;
  final String? value;
  final String? candidate;
  final double confidence;
  final bool isUncertain;
  final List<double> bounds;

  factory SudokuCellRecognition.fromMap(Map<Object?, Object?> map) {
    final bounds = map['bounds'];
    return SudokuCellRecognition(
      row: map['row'] as int,
      column: map['column'] as int,
      value: map['value'] as String?,
      candidate: map['candidate'] as String?,
      confidence: (map['confidence'] as num).toDouble(),
      isUncertain: map['isUncertain'] as bool,
      bounds: (bounds as List<Object?>)
          .map((coordinate) => (coordinate as num).toDouble())
          .toList(growable: false),
    );
  }
}

class SudokuDetection {
  const SudokuDetection({
    required this.rows,
    required this.columns,
    required this.bounds,
    required this.cells,
    required this.confidence,
  });

  final int rows;
  final int columns;
  final List<double> bounds;
  final List<SudokuCellRecognition> cells;
  final double confidence;

  factory SudokuDetection.fromMap(Map<Object?, Object?> map) {
    final rawCells = map['cells'];
    final rawBounds = map['bounds'];
    if (map['rows'] != 9 || map['columns'] != 9) {
      throw const FormatException('The detected grid is not a 9 by 9 Sudoku.');
    }
    if (rawCells is! List<Object?> || rawCells.length != 81) {
      throw const FormatException('The recognizer did not return 81 cells.');
    }
    if (rawBounds is! List<Object?> || rawBounds.length != 4) {
      throw const FormatException('The grid boundary data is incomplete.');
    }
    return SudokuDetection(
      rows: 9,
      columns: 9,
      bounds: rawBounds
          .map((coordinate) => (coordinate as num).toDouble())
          .toList(growable: false),
      cells: rawCells
          .map(
            (cell) => SudokuCellRecognition.fromMap(
              Map<Object?, Object?>.from(cell as Map),
            ),
          )
          .toList(growable: false),
      confidence: (map['confidence'] as num).toDouble(),
    );
  }
}
