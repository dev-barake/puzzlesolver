import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:puzzle_vision/app/controllers/app_controller.dart';
import 'package:puzzle_vision/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('gallery import reaches the automatic-type fallback review', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const channel = MethodChannel('puzzlevision/scanner');
    final directory = await Directory.systemTemp.createTemp(
      'puzzlevision_scanner_flow_',
    );
    final photo = File('${directory.path}/fixture.png');
    await _writeFixture(photo);

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          switch (call.method) {
            case 'getPuzzleVisionDataPath':
              return directory.path;
            case 'pickImage':
              return photo.path;
            case 'autoDetectPuzzle':
              return {
                'type': 'ambiguous',
                'processingTimeMs': 12.0,
                'heapUsedBeforeBytes': 1000,
                'heapUsedAfterBytes': 1400,
                'sudoku': _sudokuDetection(),
                'wordSearch': _wordSearchDetection(),
              };
            default:
              return null;
          }
        });

    addTearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      await tester.pumpWidget(const SizedBox.shrink());
      Get.reset();
      if (await directory.exists()) await directory.delete(recursive: true);
    });

    await tester.pumpWidget(const PuzzleVisionApp());
    await tester.pumpAndSettle();
    Get.find<AppController>().selectTab(1);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Choose image source'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose from gallery'));
    await tester.pumpAndSettle();

    final autoDetect = find.text('Auto-detect puzzle');
    await tester.ensureVisible(autoDetect);
    await tester.tap(autoDetect);
    await tester.pumpAndSettle();

    expect(find.text('Choose the puzzle type'), findsOneWidget);
    await tester.tap(find.text('Sudoku').last);
    await tester.pumpAndSettle();
    expect(find.text('Review Sudoku'), findsOneWidget);
  });
}

Future<void> _writeFixture(File file) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawColor(Colors.white, BlendMode.src);
  final image = await recorder.endRecording().toImage(64, 64);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  if (bytes == null) throw StateError('Could not encode the fixture image.');
  await file.writeAsBytes(bytes.buffer.asUint8List());
  image.dispose();
}

Map<String, Object?> _sudokuDetection() => {
  'rows': 9,
  'columns': 9,
  'bounds': [0.0, 0.0, 1.0, 1.0],
  'confidence': 1.0,
  'cells': [
    for (var index = 0; index < 81; index++)
      {
        'row': index ~/ 9,
        'column': index % 9,
        'value': null,
        'candidate': null,
        'confidence': 1.0,
        'isUncertain': false,
        'bounds': [0.0, 0.0, 1.0, 1.0],
      },
  ],
};

Map<String, Object?> _wordSearchDetection() => {
  'rows': 3,
  'columns': 3,
  'bounds': [0.0, 0.0, 1.0, 1.0],
  'confidence': 1.0,
  'words': [],
  'cells': [
    for (var index = 0; index < 9; index++)
      {
        'row': index ~/ 3,
        'column': index % 3,
        'value': 'A',
        'candidate': 'A',
        'confidence': 1.0,
        'isUncertain': false,
        'bounds': [0.0, 0.0, 1.0, 1.0],
      },
  ],
};
