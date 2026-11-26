import '../models/word_search_puzzle.dart';
import '../models/word_search_solve_result.dart';

class WordSearchValidator {
  static const minDimension = 1;
  static const maxDimension = 40;
  static const maxWords = 200;

  List<WordSearchValidationIssue> validate(WordSearchPuzzle puzzle) {
    final issues = <WordSearchValidationIssue>[];
    final rows = puzzle.grid.length;
    if (rows == 0) {
      issues.add(
        const WordSearchValidationIssue(
          WordSearchValidationIssueType.emptyGrid,
          'The letter grid is empty.',
        ),
      );
      return List.unmodifiable(issues);
    }

    final columns = puzzle.grid.first.length;
    if (columns == 0 ||
        rows < minDimension ||
        columns < minDimension ||
        rows > maxDimension ||
        columns > maxDimension) {
      issues.add(
        const WordSearchValidationIssue(
          WordSearchValidationIssueType.invalidDimensions,
          'Grid dimensions must be between 1 and 40 cells.',
        ),
      );
    }
    if (puzzle.grid.any((row) => row.length != columns)) {
      issues.add(
        const WordSearchValidationIssue(
          WordSearchValidationIssueType.raggedGrid,
          'Every row in the letter grid must have the same number of columns.',
        ),
      );
      return List.unmodifiable(issues);
    }

    for (var row = 0; row < rows; row++) {
      for (var column = 0; column < columns; column++) {
        final value = puzzle.grid[row][column].trim();
        if (!RegExp(r'^[A-Za-z]$').hasMatch(value)) {
          issues.add(
            WordSearchValidationIssue(
              WordSearchValidationIssueType.invalidLetter,
              'Cell at row ${row + 1}, column ${column + 1} must contain one letter A to Z.',
            ),
          );
        }
      }
    }

    if (puzzle.words.isEmpty) {
      issues.add(
        const WordSearchValidationIssue(
          WordSearchValidationIssueType.emptyWordList,
          'Add at least one word to find.',
        ),
      );
    } else if (puzzle.words.length > maxWords) {
      issues.add(
        const WordSearchValidationIssue(
          WordSearchValidationIssueType.invalidWord,
          'The word list cannot contain more than 200 entries.',
        ),
      );
    }
    for (var index = 0; index < puzzle.words.length; index++) {
      final word = puzzle.words[index].trim();
      if (!RegExp(r'^[A-Za-z]{2,}$').hasMatch(word) ||
          word.length > maxDimension) {
        issues.add(
          WordSearchValidationIssue(
            WordSearchValidationIssueType.invalidWord,
            'Word ${index + 1} must contain 2 to 40 letters A to Z.',
          ),
        );
      }
    }
    return List.unmodifiable(issues);
  }
}
