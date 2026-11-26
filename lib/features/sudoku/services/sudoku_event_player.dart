import '../models/sudoku_puzzle.dart';
import '../models/sudoku_solve_event.dart';
import '../models/sudoku_solve_result.dart';

class SudokuEventPlayer {
  SudokuEventPlayer({
    required SudokuPuzzle puzzle,
    required SudokuSolveResult result,
    int checkpointInterval = 64,
  })  : assert(checkpointInterval > 0),
        _events = result.events,
        _solution = result.solution,
        _checkpointInterval = checkpointInterval,
        _initialValues = List<int>.generate(
          81,
          (index) {
            final value = puzzle.grid[index ~/ 9][index % 9];
            return value ?? 0;
          },
        ) {
    _values = List<int>.from(_initialValues);
    _checkpoints[-1] = List<int>.from(_values);
  }

  final List<SudokuSolveEvent> _events;
  final List<List<int>>? _solution;
  final int _checkpointInterval;
  final List<int> _initialValues;
  final Map<int, List<int>> _checkpoints = {};
  late List<int> _values;
  int _currentIndex = -1;

  int get currentIndex => _currentIndex;
  int get eventCount => _events.length;
  bool get isComplete => _events.isNotEmpty && _currentIndex == _events.length - 1;
  bool get hasEvents => _events.isNotEmpty;
  SudokuSolveEvent? get currentEvent =>
      _currentIndex < 0 ? null : _events[_currentIndex];
  List<int> get currentValues => List<int>.unmodifiable(_values);

  List<int> get displayedValues {
    if (isComplete && _solution != null) {
      return List<int>.unmodifiable(
        _solution.expand((row) => row),
      );
    }
    return currentValues;
  }

  SudokuSolveEvent? stepForward() {
    if (_currentIndex + 1 >= _events.length) return null;
    _currentIndex++;
    final event = _events[_currentIndex];
    _apply(event, _values);
    if ((_currentIndex + 1) % _checkpointInterval == 0) {
      _checkpoints[_currentIndex] = List<int>.from(_values);
    }
    return event;
  }

  SudokuSolveEvent? stepBackward() {
    if (_currentIndex < 0) return null;
    return seek(_currentIndex - 1);
  }

  SudokuSolveEvent? seek(int targetIndex) {
    if (_events.isEmpty) return null;
    final target = targetIndex.clamp(-1, _events.length - 1);
    if (target == _currentIndex) return currentEvent;
    if (target == _currentIndex + 1) return stepForward();

    final checkpointIndex = _checkpoints.keys
        .where((index) => index <= target)
        .fold<int>(-1, (nearest, index) => index > nearest ? index : nearest);
    _values = List<int>.from(_checkpoints[checkpointIndex]!);
    for (var index = checkpointIndex + 1; index <= target; index++) {
      _apply(_events[index], _values);
      if ((index + 1) % _checkpointInterval == 0) {
        _checkpoints.putIfAbsent(index, () => List<int>.from(_values));
      }
    }
    _currentIndex = target;
    return currentEvent;
  }

  void restart() {
    _currentIndex = -1;
    _values = List<int>.from(_initialValues);
    _checkpoints
      ..clear()
      ..[-1] = List<int>.from(_values);
  }

  static void _apply(SudokuSolveEvent event, List<int> values) {
    final row = event.row;
    final column = event.column;
    if (row != null && column != null) {
      final index = row * 9 + column;
      switch (event.type) {
        case SudokuSolveEventType.valuePlaced:
          if (event.value != null) values[index] = event.value!;
        case SudokuSolveEventType.valueRemoved:
          values[index] = 0;
        case SudokuSolveEventType.candidateChecked:
        case SudokuSolveEventType.deadEnd:
        case SudokuSolveEventType.solutionFound:
        case SudokuSolveEventType.searchCompleted:
          break;
      }
    }
    if (event.type == SudokuSolveEventType.solutionFound &&
        event.gridSnapshot != null &&
        event.gridSnapshot!.length == 9 &&
        event.gridSnapshot!.every((gridRow) => gridRow.length == 9)) {
      for (var snapshotRow = 0; snapshotRow < 9; snapshotRow++) {
        for (var snapshotColumn = 0; snapshotColumn < 9; snapshotColumn++) {
          values[snapshotRow * 9 + snapshotColumn] =
              event.gridSnapshot![snapshotRow][snapshotColumn];
        }
      }
    }
  }
}
