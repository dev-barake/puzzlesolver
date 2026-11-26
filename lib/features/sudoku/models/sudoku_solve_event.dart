enum SudokuSolveEventType {
  candidateChecked,
  valuePlaced,
  deadEnd,
  valueRemoved,
  solutionFound,
  searchCompleted,
}

class SudokuSolveEvent {
  const SudokuSolveEvent({
    required this.index,
    required this.type,
    required this.row,
    required this.column,
    required this.explanation,
    this.value,
    this.candidates = const [],
    this.gridSnapshot,
  });

  final int index;
  final SudokuSolveEventType type;
  final int? row;
  final int? column;
  final int? value;
  final List<int> candidates;
  final String explanation;
  final List<List<int>>? gridSnapshot;
}
