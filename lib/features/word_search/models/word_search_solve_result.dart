import 'word_search_solution.dart';

enum WordSearchValidationIssueType {
  emptyGrid,
  invalidDimensions,
  raggedGrid,
  invalidLetter,
  emptyWordList,
  invalidWord,
}

class WordSearchValidationIssue {
  const WordSearchValidationIssue(this.type, this.message);

  final WordSearchValidationIssueType type;
  final String message;
}

class WordSearchSolveResult {
  WordSearchSolveResult({
    required this.status,
    required List<WordSearchWordResult> results,
    required List<WordSearchValidationIssue> issues,
    required List<WordSearchSolveEvent> events,
    required this.exploredCandidates,
    required this.eventsTruncated,
  })  : results = List.unmodifiable(results),
        issues = List.unmodifiable(issues),
        events = List.unmodifiable(events);

  final WordSearchSolveStatus status;
  final List<WordSearchWordResult> results;
  final List<WordSearchValidationIssue> issues;
  final List<WordSearchSolveEvent> events;
  final int exploredCandidates;
  final bool eventsTruncated;

  bool get isValid => issues.isEmpty;
  int get foundCount => results.where((result) => result.isFound).length;
  int get missingCount => results.length - foundCount;
}

enum WordSearchSolveStatus { invalidPuzzle, allFound, someMissing }

