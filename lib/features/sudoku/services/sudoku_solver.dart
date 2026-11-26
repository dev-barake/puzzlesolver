import '../models/sudoku_puzzle.dart';
import '../models/sudoku_solve_event.dart';
import '../models/sudoku_solve_result.dart';
import 'sudoku_validator.dart';

class SudokuSolver {
  SudokuSolver({
    SudokuValidator? validator,
    this.solutionLimit = 2,
    this.maxRecordedEvents = 100000,
    this.recordEvents = true,
  })  : assert(solutionLimit > 0),
        assert(maxRecordedEvents >= 0),
        _validator = validator ?? SudokuValidator();

  final SudokuValidator _validator;
  final int solutionLimit;
  final int maxRecordedEvents;
  final bool recordEvents;

  static const int _allDigitsMask = 0x3FE;

  SudokuSolveResult solve(SudokuPuzzle puzzle) {
    if (solutionLimit < 2) {
      throw ArgumentError.value(
        solutionLimit,
        'solutionLimit',
        'Must be at least two to determine whether a puzzle has multiple solutions.',
      );
    }
    final original = puzzle.grid
        .map((row) => row.map((value) => value == 0 ? null : value).toList())
        .toList();
    final validation = _validator.validate(original);
    if (!validation.isValid) {
      return SudokuSolveResult(
        status: SudokuSolveStatus.invalidPuzzle,
        solution: null,
        solutionsFound: 0,
        events: const [],
        exploredNodes: 0,
        eventsTruncated: false,
        validation: validation,
      );
    }

    final values = List<int>.filled(81, 0);
    final rowMasks = List<int>.filled(9, 0);
    final columnMasks = List<int>.filled(9, 0);
    final boxMasks = List<int>.filled(9, 0);
    for (var row = 0; row < 9; row++) {
      for (var column = 0; column < 9; column++) {
        final value = original[row][column] ?? 0;
        final index = row * 9 + column;
        values[index] = value;
        if (value == 0) continue;
        final mask = 1 << value;
        rowMasks[row] |= mask;
        columnMasks[column] |= mask;
        boxMasks[_boxIndex(row, column)] |= mask;
      }
    }

    final events = <SudokuSolveEvent>[];
    var eventsTruncated = false;
    var exploredNodes = 0;
    final solutions = <List<List<int>>>[];

    void record({
      required SudokuSolveEventType type,
      required String explanation,
      int? row,
      int? column,
      int? value,
      List<int> candidates = const [],
      List<List<int>>? snapshot,
    }) {
      if (!recordEvents) return;
      if (events.length >= maxRecordedEvents) {
        eventsTruncated = true;
        return;
      }
      events.add(
        SudokuSolveEvent(
          index: events.length,
          type: type,
          row: row,
          column: column,
          value: value,
          candidates: List.unmodifiable(candidates),
          explanation: explanation,
          gridSnapshot: snapshot == null
              ? null
              : List<List<int>>.unmodifiable(
                  snapshot.map(List<int>.unmodifiable),
                ),
        ),
      );
    }

    bool search() {
      exploredNodes++;
      var selectedIndex = -1;
      var selectedMask = 0;
      var fewestCandidates = 10;

      for (var index = 0; index < values.length; index++) {
        if (values[index] != 0) continue;
        final row = index ~/ 9;
        final column = index % 9;
        final box = _boxIndex(row, column);
        final candidateMask =
            _allDigitsMask & ~(rowMasks[row] | columnMasks[column] | boxMasks[box]);
        final candidateCount = _bitCount(candidateMask);
        if (candidateCount == 0) {
          record(
            type: SudokuSolveEventType.deadEnd,
            row: row,
            column: column,
            explanation:
                'No valid digit remains for row ${row + 1}, column ${column + 1}.',
          );
          return false;
        }
        if (candidateCount < fewestCandidates) {
          selectedIndex = index;
          selectedMask = candidateMask;
          fewestCandidates = candidateCount;
          if (candidateCount == 1) break;
        }
      }

      if (selectedIndex == -1) {
        final solvedGrid = _toGrid(values);
        if (!_validator.isSolvedGrid(solvedGrid, clues: original)) {
          throw StateError('The Sudoku search produced an invalid solution.');
        }
        solutions.add(solvedGrid);
        record(
          type: SudokuSolveEventType.solutionFound,
          explanation: 'A complete solution satisfies every Sudoku constraint.',
          snapshot: solvedGrid,
        );
        return solutions.length >= solutionLimit;
      }

      final row = selectedIndex ~/ 9;
      final column = selectedIndex % 9;
      final candidates = [
        for (var digit = 1; digit <= 9; digit++)
          if ((selectedMask & (1 << digit)) != 0) digit,
      ];

      for (final digit in candidates) {
        record(
          type: SudokuSolveEventType.candidateChecked,
          row: row,
          column: column,
          value: digit,
          candidates: candidates,
          explanation:
              'Checking $digit at row ${row + 1}, column ${column + 1}; it is absent from the row, column, and 3 by 3 box.',
        );
        final mask = 1 << digit;
        final box = _boxIndex(row, column);
        values[selectedIndex] = digit;
        rowMasks[row] |= mask;
        columnMasks[column] |= mask;
        boxMasks[box] |= mask;
        record(
          type: SudokuSolveEventType.valuePlaced,
          row: row,
          column: column,
          value: digit,
          explanation: 'Place $digit at row ${row + 1}, column ${column + 1}.',
        );

        final stopSearch = search();
        values[selectedIndex] = 0;
        rowMasks[row] &= ~mask;
        columnMasks[column] &= ~mask;
        boxMasks[box] &= ~mask;
        record(
          type: SudokuSolveEventType.valueRemoved,
          row: row,
          column: column,
          value: digit,
          explanation: stopSearch
              ? 'Remove the trial value $digit after recording the solution.'
              : 'Remove the trial value $digit while checking the remaining candidates.',
        );
        if (stopSearch) return true;
      }
      return false;
    }

    search();
    record(
      type: SudokuSolveEventType.searchCompleted,
      explanation: switch (solutions.length) {
        0 => 'Search finished without finding a valid solution.',
        1 => 'Search finished; the puzzle has exactly one solution.',
        _ => 'Search stopped after finding multiple valid solutions.',
      },
    );

    final status = switch (solutions.length) {
      0 => SudokuSolveStatus.unsolvable,
      1 => SudokuSolveStatus.uniqueSolution,
      _ => SudokuSolveStatus.multipleSolutions,
    };
    return SudokuSolveResult(
      status: status,
      solution: solutions.isEmpty ? null : solutions.first,
      solutionsFound: solutions.length,
      events: List.unmodifiable(events),
      exploredNodes: exploredNodes,
      eventsTruncated: eventsTruncated,
      validation: validation,
    );
  }

  static int _boxIndex(int row, int column) => (row ~/ 3) * 3 + column ~/ 3;

  static int _bitCount(int value) {
    var count = 0;
    while (value != 0) {
      value &= value - 1;
      count++;
    }
    return count;
  }

  static List<List<int>> _toGrid(List<int> values) => List.generate(
        9,
        (row) => List<int>.generate(9, (column) => values[row * 9 + column]),
        growable: false,
      );
}
