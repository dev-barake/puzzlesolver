import '../models/sudoku_validation_result.dart';

class SudokuValidator {
  static const size = 9;
  static const boxSize = 3;

  SudokuValidationResult validate(List<List<int?>> grid) {
    if (grid.length != size || grid.any((row) => row.length != size)) {
      return const SudokuValidationResult([
        SudokuViolation(
          type: SudokuViolationType.invalidDimensions,
          message: 'A Sudoku grid must have exactly 9 rows and 9 columns.',
        ),
      ]);
    }

    final violations = <SudokuViolation>[];
    for (var row = 0; row < size; row++) {
      for (var column = 0; column < size; column++) {
        final value = grid[row][column];
        if (value != null && (value < 1 || value > 9)) {
          violations.add(
            SudokuViolation(
              type: SudokuViolationType.invalidValue,
              row: row,
              column: column,
              message:
                  'Cell at row ${row + 1}, column ${column + 1} must be empty or contain a digit from 1 to 9.',
            ),
          );
        }
      }
    }
    if (violations.isNotEmpty) {
      return SudokuValidationResult(List.unmodifiable(violations));
    }

    for (var row = 0; row < size; row++) {
      for (var column = 0; column < size; column++) {
        final value = grid[row][column];
        if (value == null) continue;

        for (var otherColumn = column + 1; otherColumn < size; otherColumn++) {
          if (grid[row][otherColumn] == value) {
            violations.add(
              SudokuViolation(
                type: SudokuViolationType.duplicateInRow,
                row: row,
                column: column,
                relatedRow: row,
                relatedColumn: otherColumn,
                message: 'Digit $value appears more than once in row ${row + 1}.',
              ),
            );
          }
        }
        for (var otherRow = row + 1; otherRow < size; otherRow++) {
          if (grid[otherRow][column] == value) {
            violations.add(
              SudokuViolation(
                type: SudokuViolationType.duplicateInColumn,
                row: row,
                column: column,
                relatedRow: otherRow,
                relatedColumn: column,
                message:
                    'Digit $value appears more than once in column ${column + 1}.',
              ),
            );
          }
        }

        final boxRowStart = row ~/ boxSize * boxSize;
        final boxColumnStart = column ~/ boxSize * boxSize;
        for (var otherRow = boxRowStart;
            otherRow < boxRowStart + boxSize;
            otherRow++) {
          for (var otherColumn = boxColumnStart;
              otherColumn < boxColumnStart + boxSize;
              otherColumn++) {
            if (otherRow < row ||
                (otherRow == row && otherColumn <= column)) {
              continue;
            }
            if (grid[otherRow][otherColumn] == value) {
              violations.add(
                SudokuViolation(
                  type: SudokuViolationType.duplicateInBox,
                  row: row,
                  column: column,
                  relatedRow: otherRow,
                  relatedColumn: otherColumn,
                  message:
                      'Digit $value appears more than once in the same 3 by 3 box.',
                ),
              );
            }
          }
        }
      }
    }
    return SudokuValidationResult(List.unmodifiable(violations));
  }

  Set<int> candidatesFor(List<List<int?>> grid, int row, int column) {
    if (grid.length != size || grid.any((cells) => cells.length != size)) {
      return const {};
    }
    if (row < 0 || row >= size || column < 0 || column >= size) {
      return const {};
    }
    if (grid[row][column] != null) return const {};

    final unavailable = <int>{};
    for (var index = 0; index < size; index++) {
      final rowValue = grid[row][index];
      final columnValue = grid[index][column];
      if (rowValue != null) unavailable.add(rowValue);
      if (columnValue != null) unavailable.add(columnValue);
    }
    final boxRowStart = row ~/ boxSize * boxSize;
    final boxColumnStart = column ~/ boxSize * boxSize;
    for (var boxRow = boxRowStart; boxRow < boxRowStart + boxSize; boxRow++) {
      for (var boxColumn = boxColumnStart;
          boxColumn < boxColumnStart + boxSize;
          boxColumn++) {
        final value = grid[boxRow][boxColumn];
        if (value != null) unavailable.add(value);
      }
    }
    return Set.unmodifiable(
      Iterable<int>.generate(size, (index) => index + 1)
          .where((value) => !unavailable.contains(value)),
    );
  }

  bool isSolvedGrid(List<List<int?>> grid, {List<List<int?>>? clues}) {
    if (grid.length != size ||
        grid.any((row) => row.length != size) ||
        grid.any((row) => row.any((value) => value == null))) {
      return false;
    }
    if (!validate(grid).isValid) return false;
    if (clues == null) return true;
    if (clues.length != size || clues.any((row) => row.length != size)) {
      return false;
    }
    for (var row = 0; row < size; row++) {
      for (var column = 0; column < size; column++) {
        final clue = clues[row][column];
        if (clue != null && grid[row][column] != clue) return false;
      }
    }
    return true;
  }
}
