import 'sudoku_solve_event.dart';
import 'sudoku_validation_result.dart';

enum SudokuSolveStatus {
  invalidPuzzle,
  unsolvable,
  uniqueSolution,
  multipleSolutions,
}

class SudokuSolveResult {
  const SudokuSolveResult({
    required this.status,
    required this.solution,
    required this.solutionsFound,
    required this.events,
    required this.exploredNodes,
    required this.eventsTruncated,
    required this.validation,
  });

  final SudokuSolveStatus status;
  final List<List<int>>? solution;
  final int solutionsFound;
  final List<SudokuSolveEvent> events;
  final int exploredNodes;
  final bool eventsTruncated;
  final SudokuValidationResult validation;
}
