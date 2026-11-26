import '../models/word_search_solution.dart';
import '../models/word_search_solve_result.dart';

class WordSearchEventPlayer {
  WordSearchEventPlayer({
    required this.result,
    this.checkpointInterval = 128,
  }) : assert(checkpointInterval > 0) {
    _checkpoints[-1] = _snapshot();
  }

  final WordSearchSolveResult result;
  final int checkpointInterval;
  final Map<int, _PlaybackSnapshot> _checkpoints = {};

  int _currentIndex = -1;
  int? _activeWordIndex;
  List<WordSearchCoordinate> _candidatePath = const [];
  bool _candidateRejected = false;
  final Map<int, WordSearchWordPath> _foundPaths = {};
  final Map<int, WordSearchWordStatus> _wordStatuses = {};

  int get currentIndex => _currentIndex;
  int get eventCount => result.events.length;
  int? get activeWordIndex => _activeWordIndex;
  List<WordSearchCoordinate> get candidatePath =>
      List.unmodifiable(_candidatePath);
  bool get candidateRejected => _candidateRejected;
  bool get isComplete => eventCount > 0 && _currentIndex == eventCount - 1;
  bool get hasEvents => eventCount > 0;
  WordSearchSolveEvent? get currentEvent =>
      _currentIndex < 0 ? null : result.events[_currentIndex];
  Map<int, WordSearchWordPath> get foundPaths =>
      Map.unmodifiable(_foundPaths);
  Map<int, WordSearchWordStatus> get wordStatuses =>
      Map.unmodifiable(_wordStatuses);

  WordSearchSolveEvent? stepForward() {
    if (_currentIndex + 1 >= eventCount) return null;
    _currentIndex++;
    _apply(result.events[_currentIndex]);
    if ((_currentIndex + 1) % checkpointInterval == 0) {
      _checkpoints[_currentIndex] = _snapshot();
    }
    return currentEvent;
  }

  WordSearchSolveEvent? stepBackward() {
    if (_currentIndex < 0) return null;
    return seek(_currentIndex - 1);
  }

  WordSearchSolveEvent? seek(int requestedIndex) {
    if (eventCount == 0) return null;
    final target = requestedIndex.clamp(-1, eventCount - 1);
    if (target == _currentIndex) return currentEvent;
    if (target == _currentIndex + 1) return stepForward();

    final checkpointIndex = _checkpoints.keys
        .where((index) => index <= target)
        .fold<int>(-1, (nearest, index) => index > nearest ? index : nearest);
    _restore(_checkpoints[checkpointIndex]!);
    for (var index = checkpointIndex + 1; index <= target; index++) {
      _apply(result.events[index]);
      if ((index + 1) % checkpointInterval == 0) {
        _checkpoints.putIfAbsent(index, _snapshot);
      }
    }
    _currentIndex = target;
    return currentEvent;
  }

  void restart() {
    _currentIndex = -1;
    _restore(_checkpoints[-1]!);
  }

  _PlaybackSnapshot _snapshot() => _PlaybackSnapshot(
        activeWordIndex: _activeWordIndex,
        candidatePath: List.of(_candidatePath),
        candidateRejected: _candidateRejected,
        foundPaths: Map.of(_foundPaths),
        wordStatuses: Map.of(_wordStatuses),
      );

  void _restore(_PlaybackSnapshot snapshot) {
    _activeWordIndex = snapshot.activeWordIndex;
    _candidatePath = List.of(snapshot.candidatePath);
    _candidateRejected = snapshot.candidateRejected;
    _foundPaths
      ..clear()
      ..addAll(snapshot.foundPaths);
    _wordStatuses
      ..clear()
      ..addAll(snapshot.wordStatuses);
  }

  void _apply(WordSearchSolveEvent event) {
    switch (event.type) {
      case WordSearchSolveEventType.wordStarted:
        _activeWordIndex = event.wordIndex;
        _candidatePath = const [];
        _candidateRejected = false;
      case WordSearchSolveEventType.candidateStarted:
      case WordSearchSolveEventType.letterMatched:
        _activeWordIndex = event.wordIndex;
        _candidatePath = event.path;
        _candidateRejected = false;
      case WordSearchSolveEventType.candidateRejected:
        _activeWordIndex = event.wordIndex;
        _candidatePath = event.path;
        _candidateRejected = true;
      case WordSearchSolveEventType.wordFound:
        _activeWordIndex = event.wordIndex;
        _candidatePath = event.path;
        _candidateRejected = false;
        final cells = event.path;
        if (event.direction != null && cells.isNotEmpty) {
          _foundPaths[event.wordIndex] = WordSearchWordPath(
            word: event.word,
            cells: cells,
            direction: event.direction!,
            isReversed: _isReverseDirection(event.direction!),
          );
        }
        _wordStatuses[event.wordIndex] = WordSearchWordStatus.found;
      case WordSearchSolveEventType.wordMissing:
        _activeWordIndex = event.wordIndex;
        _candidatePath = const [];
        _candidateRejected = false;
        _wordStatuses[event.wordIndex] = WordSearchWordStatus.missing;
    }
  }

  static bool _isReverseDirection(WordSearchDirection direction) =>
      direction == WordSearchDirection.rightToLeft ||
      direction == WordSearchDirection.bottomToTop ||
      direction == WordSearchDirection.upLeft ||
      direction == WordSearchDirection.upRight;
}

class _PlaybackSnapshot {
  const _PlaybackSnapshot({
    required this.activeWordIndex,
    required this.candidatePath,
    required this.candidateRejected,
    required this.foundPaths,
    required this.wordStatuses,
  });

  final int? activeWordIndex;
  final List<WordSearchCoordinate> candidatePath;
  final bool candidateRejected;
  final Map<int, WordSearchWordPath> foundPaths;
  final Map<int, WordSearchWordStatus> wordStatuses;
}
