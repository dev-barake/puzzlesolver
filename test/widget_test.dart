import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:puzzle_vision/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('App opens on the PuzzleVision home screen', (
    WidgetTester tester,
  ) async {
    const channel = MethodChannel('puzzlevision/scanner');
    final dataDirectory = await Directory.systemTemp.createTemp(
      'puzzlevision_widget_test_',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      channel,
      (call) async => dataDirectory.path,
    );
    addTearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      if (await dataDirectory.exists()) {
        await dataDirectory.delete(recursive: true);
      }
    });

    await tester.pumpWidget(const PuzzleVisionApp());
    await tester.pumpAndSettle();

    expect(find.text('PuzzleVision'), findsOneWidget);
    expect(find.text('Choose a puzzle to solve'), findsOneWidget);
    expect(find.text('Sudoku samples'), findsOneWidget);
    expect(find.text('Have your own puzzle?'), findsOneWidget);
  });
}
