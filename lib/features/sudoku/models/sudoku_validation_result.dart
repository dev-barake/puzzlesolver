enum SudokuViolationType {
  invalidDimensions,
  invalidValue,
  duplicateInRow,
  duplicateInColumn,
  duplicateInBox,
}

class SudokuViolation {
  const SudokuViolation({
    required this.type,
    required this.message,
    this.row,
    this.column,
    this.relatedRow,
    this.relatedColumn,
  });

  final SudokuViolationType type;
  final String message;
  final int? row;
  final int? column;
  final int? relatedRow;
  final int? relatedColumn;
}

class SudokuValidationResult {
  const SudokuValidationResult(this.violations);

  final List<SudokuViolation> violations;

  bool get isValid => violations.isEmpty;

  Set<(int row, int column)> get conflictingCells => {
        for (final violation in violations)
          if (violation.row != null && violation.column != null)
            (violation.row!, violation.column!),
        for (final violation in violations)
          if (violation.relatedRow != null &&
              violation.relatedColumn != null)
            (violation.relatedRow!, violation.relatedColumn!),
      };
}
