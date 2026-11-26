import '../models/word_search_puzzle.dart';
import '../models/word_search_solution.dart';
import '../models/word_search_solve_result.dart';
import 'word_search_validator.dart';

class WordSearchSolver {
  WordSearchSolver({
    WordSearchValidator? validator,
    this.maxRecordedEvents = 50000,
    this.recordEvents = true,
  })  : assert(maxRecordedEvents >= 0),
        _validator = validator ?? WordSearchValidator();

  final WordSearchValidator _validator;
  final int maxRecordedEvents;
  final bool recordEvents;

  static const _directions = WordSearchDirection.values;

  /// Picks the first match by word-list order, then row-major cell order,
  /// followed by [WordSearchDirection.values] order.
  WordSearchSolveResult solve(WordSearchPuzzle puzzle) {
    final issues = _validator.validate(puzzle);
    if (issues.isNotEmpty) {
      return WordSearchSolveResult(
        status: WordSearchSolveStatus.invalidPuzzle,
        results: const [],
        issues: issues,
        events: const [],
        exploredCandidates: 0,
        eventsTruncated: false,
      );
    }

    final grid = puzzle.grid
        .map((row) => row.map((letter) => letter.trim().toUpperCase()).toList())
        .toList(growable: false);
    final results = <WordSearchWordResult>[];
    final events = <WordSearchSolveEvent>[];
    var eventsTruncated = false;
    var exploredCandidates = 0;

    void record({
      required WordSearchSolveEventType type,
      required int wordIndex,
      required String word,
      required String explanation,
      int? row,
      int? column,
      WordSearchDirection? direction,
      int? letterIndex,
      int matchedLetters = 0,
      List<WordSearchCoordinate> path = const [],
    }) {
      if (!recordEvents) return;
      if (events.length >= maxRecordedEvents) {
        eventsTruncated = true;
        return;
      }
      events.add(
        WordSearchSolveEvent(
          index: events.length,
          type: type,
          wordIndex: wordIndex,
          word: word,
          explanation: explanation,
          row: row,
          column: column,
          direction: direction,
          letterIndex: letterIndex,
          matchedLetters: matchedLetters,
          path: path,
        ),
      );
    }

    for (var wordIndex = 0; wordIndex < puzzle.words.length; wordIndex++) {
      final word = puzzle.words[wordIndex].trim().toUpperCase();
      record(
        type: WordSearchSolveEventType.wordStarted,
        wordIndex: wordIndex,
        word: word,
        explanation: 'Search for $word in the eight straight-line directions.',
      );

      WordSearchWordPath? foundPath;
      search:
      for (var row = 0; row < grid.length; row++) {
        for (var column = 0; column < grid[row].length; column++) {
          if (grid[row][column] != word[0]) continue;
          for (final direction in _directions) {
            exploredCandidates++;
            final path = <WordSearchCoordinate>[];
            var matched = 0;
            var currentRow = row;
            var currentColumn = column;

            while (matched < word.length &&
                _isInside(grid, currentRow, currentColumn) &&
                grid[currentRow][currentColumn] == word[matched]) {
              path.add(WordSearchCoordinate(currentRow, currentColumn));
              record(
                type: matched == 0
                    ? WordSearchSolveEventType.candidateStarted
                    : WordSearchSolveEventType.letterMatched,
                wordIndex: wordIndex,
                word: word,
                row: currentRow,
                column: currentColumn,
                direction: direction,
                letterIndex: matched,
                matchedLetters: matched + 1,
                path: path,
                explanation: matched == 0
                    ? 'Start matching $word at row ${row + 1}, column ${column + 1}, moving ${direction.label}.'
                    : 'Letter ${matched + 1} matches at row ${currentRow + 1}, column ${currentColumn + 1}.',
              );
              matched++;
              currentRow += direction.rowDelta;
              currentColumn += direction.columnDelta;
            }

            if (matched == word.length) {
              final reversed = switch (direction) {
                WordSearchDirection.rightToLeft ||
                WordSearchDirection.bottomToTop ||
                WordSearchDirection.upLeft ||
                WordSearchDirection.upRight =>
                  true,
                _ => false,
              };
              final candidate = WordSearchWordPath(
                word: word,
                cells: path,
                direction: direction,
                isReversed: reversed,
              );
              if (!validatePath(grid, candidate)) {
                throw StateError(
                  'The word search solver produced an invalid path for $word.',
                );
              }
              foundPath = candidate;
              record(
                type: WordSearchSolveEventType.wordFound,
                wordIndex: wordIndex,
                word: word,
                row: row,
                column: column,
                direction: direction,
                matchedLetters: matched,
                path: path,
                explanation: reversed
                    ? '$word was found in reverse, moving ${direction.label}.'
                    : '$word was found moving ${direction.label}.',
              );
              break search;
            }

            record(
              type: WordSearchSolveEventType.candidateRejected,
              wordIndex: wordIndex,
              word: word,
              row: row,
              column: column,
              direction: direction,
              letterIndex: matched,
              matchedLetters: matched,
              path: path,
              explanation: matched == 0
                  ? 'The next cell is outside the grid.'
                  : 'This direction matched $matched of ${word.length} letters before the sequence ended.',
            );
          }
        }
      }

      if (foundPath == null) {
        results.add(
          WordSearchWordResult(
            word: word,
            status: WordSearchWordStatus.missing,
          ),
        );
        record(
          type: WordSearchSolveEventType.wordMissing,
          wordIndex: wordIndex,
          word: word,
          explanation:
              '$word was not found in any of the eight directions. Check the word and grid letters.',
        );
      } else {
        results.add(
          WordSearchWordResult(
            word: word,
            status: WordSearchWordStatus.found,
            path: foundPath,
          ),
        );
      }
    }

    final foundCount = results.where((result) => result.isFound).length;
    return WordSearchSolveResult(
      status: foundCount == results.length
          ? WordSearchSolveStatus.allFound
          : WordSearchSolveStatus.someMissing,
      results: results,
      issues: const [],
      events: events,
      exploredCandidates: exploredCandidates,
      eventsTruncated: eventsTruncated,
    );
  }

  bool validatePath(List<List<String>> grid, WordSearchWordPath path) {
    if (grid.isEmpty ||
        grid.any((row) => row.length != grid.first.length) ||
        path.word.length < 2 ||
        path.cells.length != path.word.length) {
      return false;
    }
    for (var index = 0; index < path.cells.length; index++) {
      final cell = path.cells[index];
      if (!_isInside(grid, cell.row, cell.column)) return false;
      if (index > 0) {
        final previous = path.cells[index - 1];
        if (cell.row - previous.row != path.direction.rowDelta ||
            cell.column - previous.column != path.direction.columnDelta) {
          return false;
        }
      }
    }
    final spelled = path.cells
        .map((cell) => grid[cell.row][cell.column].trim().toUpperCase())
        .join();
    return spelled == path.word;
  }

  bool _isInside(List<List<String>> grid, int row, int column) =>
      row >= 0 &&
      row < grid.length &&
      column >= 0 &&
      column < grid.first.length;
}
