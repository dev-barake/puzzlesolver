import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_vision/app/models/app_preferences.dart';

void main() {
  test('serializes saved app preferences', () {
    const preferences = AppPreferences(
      themeMode: ThemeMode.dark,
      animationSpeed: 2.5,
      hapticFeedback: false,
      openScannerByDefault: true,
    );

    final restored = AppPreferences.fromJson(preferences.toJson());

    expect(restored.themeMode, ThemeMode.dark);
    expect(restored.animationSpeed, 2.5);
    expect(restored.hapticFeedback, isFalse);
    expect(restored.openScannerByDefault, isTrue);
  });

  test('bounds corrupted animation speed and defaults invalid theme', () {
    final restored = AppPreferences.fromJson({
      'themeMode': 'unknown',
      'animationSpeed': 100,
      'hapticFeedback': false,
    });

    expect(restored.themeMode, ThemeMode.system);
    expect(restored.animationSpeed, 4);
    expect(restored.hapticFeedback, isFalse);
  });
}
