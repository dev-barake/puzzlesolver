import '../../../features/sudoku/models/sudoku_puzzle.dart';
import '../../../features/sudoku/models/sudoku_solve_result.dart';
import '../../../features/word_search/models/word_search_puzzle.dart';
import '../../../features/word_search/models/word_search_solve_result.dart';

enum SavedPuzzleType { sudoku, wordSearch }

class HistoryRecord {
  const HistoryRecord({
    required this.id,
    required this.type,
    required this.title,
    required this.createdAt,
    this.sudokuGrid,
    this.wordGrid,
    this.words = const [],
    this.status = '',
    this.solutionData,
    this.originalImagePath,
  });

  final String id;
  final SavedPuzzleType type;
  final String title;
  final DateTime createdAt;
  final List<List<int?>>? sudokuGrid;
  final List<List<String>>? wordGrid;
  final List<String> words;
  final String status;
  final Map<String, dynamic>? solutionData;
  final String? originalImagePath;

  HistoryRecord copyWith({String? originalImagePath}) => HistoryRecord(
        id: id,
        type: type,
        title: title,
        createdAt: createdAt,
        sudokuGrid: sudokuGrid,
        wordGrid: wordGrid,
        words: words,
        status: status,
        solutionData: solutionData,
        originalImagePath: originalImagePath ?? this.originalImagePath,
      );

  factory HistoryRecord.fromSudoku({
    required String title,
    required SudokuPuzzle puzzle,
    required SudokuSolveResult result,
  }) {
    final grid = puzzle.grid
        .map((row) => row.map((value) => value == 0 ? null : value).toList())
        .toList(growable: false);
    final timestamp = DateTime.now();
    return HistoryRecord(
      id: timestamp.microsecondsSinceEpoch.toString(),
      type: SavedPuzzleType.sudoku,
      title: title,
      createdAt: timestamp,
      sudokuGrid: grid,
      status: result.status.name,
      solutionData: result.solution == null
          ? null
          : {'grid': result.solution},
    );
  }

  factory HistoryRecord.fromWordSearch({
    required String title,
    required WordSearchPuzzle puzzle,
    required WordSearchSolveResult result,
  }) {
    final timestamp = DateTime.now();
    return HistoryRecord(
      id: timestamp.microsecondsSinceEpoch.toString(),
      type: SavedPuzzleType.wordSearch,
      title: title,
      createdAt: timestamp,
      wordGrid: puzzle.grid,
      words: puzzle.words,
      status: result.status.name,
      solutionData: {
        'results': [
          for (final wordResult in result.results)
            {
              'word': wordResult.word,
              'status': wordResult.status.name,
              if (wordResult.path case final path?)
                'path': {
                  'cells': [
                    for (final cell in path.cells)
                      {'row': cell.row, 'column': cell.column},
                  ],
                  'direction': path.direction.name,
                  'isReversed': path.isReversed,
                },
            },
        ],
      },
    );
  }

  factory HistoryRecord.fromJson(Map<String, dynamic> json) {
    final type = SavedPuzzleType.values.firstWhere(
      (value) => value.name == json['type'],
      orElse: () => throw const FormatException('Unknown saved puzzle type.'),
    );
    final id = json['id'];
    final title = json['title'];
    final createdAt = DateTime.tryParse(json['createdAt'] as String? ?? '');
    if (id is! String || title is! String || createdAt == null) {
      throw const FormatException('Saved puzzle metadata is invalid.');
    }

    if (type == SavedPuzzleType.sudoku) {
      final rawGrid = json['grid'];
      if (rawGrid is! List || rawGrid.length != 9) {
        throw const FormatException('Saved Sudoku grid dimensions are invalid.');
      }
      final grid = rawGrid.map<List<int?>>((row) {
        if (row is! List || row.length != 9) {
          throw const FormatException('Saved Sudoku row is invalid.');
        }
        return row.map<int?>((value) {
          if (value == null) return null;
          if (value is! int || value < 1 || value > 9) {
            throw const FormatException('Saved Sudoku clue is invalid.');
          }
          return value;
        }).toList(growable: false);
      }).toList(growable: false);
      return HistoryRecord(
        id: id,
        type: type,
        title: title,
        createdAt: createdAt,
        sudokuGrid: grid,
        status: json['status'] as String? ?? '',
        solutionData: _readSolutionData(json['solution']),
        originalImagePath: json['originalImagePath'] as String?,
      );
    }

    final rawGrid = json['grid'];
    final rawWords = json['words'];
    if (rawGrid is! List || rawGrid.isEmpty || rawWords is! List) {
      throw const FormatException('Saved Word Search data is invalid.');
    }
    final grid = rawGrid.map<List<String>>((row) {
      if (row is! List || row.isEmpty) {
        throw const FormatException('Saved Word Search row is invalid.');
      }
      return row.map<String>((value) {
        if (value is! String || value.length != 1) {
          throw const FormatException('Saved letter cell is invalid.');
        }
        return value;
      }).toList(growable: false);
    }).toList(growable: false);
    final columnCount = grid.first.length;
    if (grid.any((row) => row.length != columnCount)) {
      throw const FormatException('Saved Word Search grid is ragged.');
    }
    final words = rawWords.map<String>((word) {
      if (word is! String || word.length < 2) {
        throw const FormatException('Saved word list contains an invalid word.');
      }
      return word;
    }).toList(growable: false);
    return HistoryRecord(
      id: id,
      type: type,
      title: title,
      createdAt: createdAt,
      wordGrid: grid,
      words: words,
      status: json['status'] as String? ?? '',
      solutionData: _readSolutionData(json['solution']),
      originalImagePath: json['originalImagePath'] as String?,
    );
  }

  SudokuPuzzle toSudokuPuzzle() {
    final grid = sudokuGrid;
    if (type != SavedPuzzleType.sudoku || grid == null) {
      throw StateError('This history record is not a Sudoku puzzle.');
    }
    return SudokuPuzzle(grid: grid, recognition: const []);
  }

  WordSearchPuzzle toWordSearchPuzzle() {
    final grid = wordGrid;
    if (type != SavedPuzzleType.wordSearch || grid == null) {
      throw StateError('This history record is not a Word Search puzzle.');
    }
    return WordSearchPuzzle(
      grid: grid,
      words: words,
      recognition: const [],
    );
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'type': type.name,
        'title': title,
        'createdAt': createdAt.toIso8601String(),
        'status': status,
        if (originalImagePath != null) 'originalImagePath': originalImagePath,
        if (solutionData != null) 'solution': solutionData,
        if (sudokuGrid != null) 'grid': sudokuGrid,
        if (wordGrid != null) 'grid': wordGrid,
        if (type == SavedPuzzleType.wordSearch) 'words': words,
      };

  static Map<String, dynamic>? _readSolutionData(Object? value) {
    if (value == null) return null;
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Saved solution data is invalid.');
    }
    return value;
  }

}
