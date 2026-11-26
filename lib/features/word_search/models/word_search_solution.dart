enum WordSearchDirection {
  leftToRight(0, 1, 'left to right'),
  rightToLeft(0, -1, 'right to left'),
  topToBottom(1, 0, 'top to bottom'),
  bottomToTop(-1, 0, 'bottom to top'),
  downRight(1, 1, 'diagonal down-right'),
  upLeft(-1, -1, 'diagonal up-left'),
  downLeft(1, -1, 'diagonal down-left'),
  upRight(-1, 1, 'diagonal up-right');

  const WordSearchDirection(this.rowDelta, this.columnDelta, this.label);

  final int rowDelta;
  final int columnDelta;
  final String label;
}

class WordSearchCoordinate {
  const WordSearchCoordinate(this.row, this.column);

  final int row;
  final int column;

  @override
  bool operator ==(Object other) =>
      other is WordSearchCoordinate &&
      other.row == row &&
      other.column == column;

  @override
  int get hashCode => Object.hash(row, column);
}

class WordSearchWordPath {
  WordSearchWordPath({
    required this.word,
    required List<WordSearchCoordinate> cells,
    required this.direction,
    required this.isReversed,
  }) : cells = List.unmodifiable(cells);

  final String word;
  final List<WordSearchCoordinate> cells;
  final WordSearchDirection direction;
  final bool isReversed;

  WordSearchCoordinate get start => cells.first;
  WordSearchCoordinate get end => cells.last;
}

enum WordSearchWordStatus { found, missing }

class WordSearchWordResult {
  const WordSearchWordResult({
    required this.word,
    required this.status,
    this.path,
  });

  final String word;
  final WordSearchWordStatus status;
  final WordSearchWordPath? path;

  bool get isFound => status == WordSearchWordStatus.found;
}

enum WordSearchSolveEventType {
  wordStarted,
  candidateStarted,
  letterMatched,
  candidateRejected,
  wordFound,
  wordMissing,
}

class WordSearchSolveEvent {
  WordSearchSolveEvent({
    required this.index,
    required this.type,
    required this.wordIndex,
    required this.word,
    required this.explanation,
    this.row,
    this.column,
    this.direction,
    this.letterIndex,
    this.matchedLetters = 0,
    List<WordSearchCoordinate> path = const [],
  }) : path = List.unmodifiable(path);

  final int index;
  final WordSearchSolveEventType type;
  final int wordIndex;
  final String word;
  final String explanation;
  final int? row;
  final int? column;
  final WordSearchDirection? direction;
  final int? letterIndex;
  final int matchedLetters;
  final List<WordSearchCoordinate> path;
}
