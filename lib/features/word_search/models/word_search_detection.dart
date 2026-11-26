class WordSearchCellDetection {
  const WordSearchCellDetection({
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

  factory WordSearchCellDetection.fromMap(Map<Object?, Object?> map) {
    final bounds = map['bounds'];
    return WordSearchCellDetection(
      row: map['row'] as int,
      column: map['column'] as int,
      value: map['value'] as String?,
      candidate: map['candidate'] as String?,
      confidence: (map['confidence'] as num).toDouble(),
      isUncertain: map['isUncertain'] as bool,
      bounds: (bounds as List<Object?>)
          .map((value) => (value as num).toDouble())
          .toList(growable: false),
    );
  }
}

class DetectedWord {
  const DetectedWord({
    required this.value,
    required this.confidence,
    required this.isUncertain,
  });

  final String value;
  final double confidence;
  final bool isUncertain;

  factory DetectedWord.fromMap(Map<Object?, Object?> map) => DetectedWord(
        value: map['value'] as String,
        confidence: (map['confidence'] as num).toDouble(),
        isUncertain: map['isUncertain'] as bool,
      );
}

class WordSearchDetection {
  const WordSearchDetection({
    required this.rows,
    required this.columns,
    required this.bounds,
    required this.cells,
    required this.words,
    required this.confidence,
  });

  final int rows;
  final int columns;
  final List<double> bounds;
  final List<WordSearchCellDetection> cells;
  final List<DetectedWord> words;
  final double confidence;

  factory WordSearchDetection.fromMap(Map<Object?, Object?> map) {
    final rows = map['rows'] as int;
    final columns = map['columns'] as int;
    final rawCells = map['cells'];
    final rawWords = map['words'];
    final rawBounds = map['bounds'];
    if (rows < 3 || rows > 20 || columns < 3 || columns > 20) {
      throw const FormatException(
        'The detected letter grid must have 3 to 20 rows and columns.',
      );
    }
    if (rawCells is! List<Object?> || rawCells.length != rows * columns) {
      throw const FormatException('The recognizer returned an incomplete grid.');
    }
    if (rawBounds is! List<Object?> || rawBounds.length != 4) {
      throw const FormatException('The detected grid boundaries are incomplete.');
    }
    if (rawWords is! List<Object?>) {
      throw const FormatException('The detected word list is incomplete.');
    }
    return WordSearchDetection(
      rows: rows,
      columns: columns,
      bounds: rawBounds
          .map((value) => (value as num).toDouble())
          .toList(growable: false),
      cells: rawCells
          .map(
            (cell) => WordSearchCellDetection.fromMap(
              Map<Object?, Object?>.from(cell as Map),
            ),
          )
          .toList(growable: false),
      words: rawWords
          .map(
            (word) => DetectedWord.fromMap(
              Map<Object?, Object?>.from(word as Map),
            ),
          )
          .toList(growable: false),
      confidence: (map['confidence'] as num).toDouble(),
    );
  }
}
