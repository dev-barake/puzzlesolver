import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_vision/features/sudoku/models/sudoku_detection.dart';
import 'package:puzzle_vision/features/word_search/models/word_search_detection.dart';

Map<String, Object?> _recognitionCell({
  required int row,
  required int column,
}) =>
    {
      'row': row,
      'column': column,
      'value': '1',
      'candidate': '1',
      'confidence': 0.9,
      'isUncertain': false,
      'bounds': [0.0, 0.0, 0.1, 0.1],
    };

void main() {
  test('parses a complete Sudoku detection and rejects incomplete cells', () {
    final cells = [
      for (var row = 0; row < 9; row++)
        for (var column = 0; column < 9; column++)
          _recognitionCell(row: row, column: column),
    ];
    final detection = SudokuDetection.fromMap({
      'rows': 9,
      'columns': 9,
      'bounds': [0.0, 0.0, 1.0, 1.0],
      'cells': cells,
      'confidence': 0.9,
    });

    expect(detection.cells, hasLength(81));
    expect(detection.cells.last.row, 8);
    expect(detection.cells.last.column, 8);
    expect(detection.cells.first.confidence, 0.9);

    expect(
      () => SudokuDetection.fromMap({
        'rows': 9,
        'columns': 9,
        'bounds': [0.0, 0.0, 1.0, 1.0],
        'cells': cells.take(80).toList(),
        'confidence': 0.9,
      }),
      throwsFormatException,
    );
  });

  test('parses rectangular Word Search detections and checks dimensions', () {
    final cells = [
      for (var row = 0; row < 3; row++)
        for (var column = 0; column < 5; column++)
          _recognitionCell(row: row, column: column),
    ];
    final detection = WordSearchDetection.fromMap({
      'rows': 3,
      'columns': 5,
      'bounds': [0.0, 0.0, 1.0, 1.0],
      'cells': cells,
      'words': [
        {'value': 'CAT', 'confidence': 0.8, 'isUncertain': true},
      ],
      'confidence': 0.85,
    });

    expect(detection.rows, 3);
    expect(detection.columns, 5);
    expect(detection.cells, hasLength(15));
    expect(detection.words.single.isUncertain, isTrue);

    expect(
      () => WordSearchDetection.fromMap({
        'rows': 2,
        'columns': 5,
        'bounds': [0.0, 0.0, 1.0, 1.0],
        'cells': cells,
        'words': const [],
        'confidence': 0.85,
      }),
      throwsFormatException,
    );
  });
}
