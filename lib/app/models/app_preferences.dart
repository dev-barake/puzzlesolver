import 'package:flutter/material.dart';

class AppPreferences {
  const AppPreferences({
    this.themeMode = ThemeMode.system,
    this.animationSpeed = 1,
    this.hapticFeedback = true,
    this.openScannerByDefault = false,
  });

  final ThemeMode themeMode;
  final double animationSpeed;
  final bool hapticFeedback;
  final bool openScannerByDefault;

  AppPreferences copyWith({
    ThemeMode? themeMode,
    double? animationSpeed,
    bool? hapticFeedback,
    bool? openScannerByDefault,
  }) =>
      AppPreferences(
        themeMode: themeMode ?? this.themeMode,
        animationSpeed: animationSpeed ?? this.animationSpeed,
        hapticFeedback: hapticFeedback ?? this.hapticFeedback,
        openScannerByDefault:
            openScannerByDefault ?? this.openScannerByDefault,
      );

  factory AppPreferences.fromJson(Map<String, dynamic> json) {
    final theme =
        ThemeMode.values.where((value) => value.name == json['themeMode']);
    final rawSpeed = json['animationSpeed'];
    final speed = rawSpeed is num ? rawSpeed.toDouble() : 1.0;
    return AppPreferences(
      themeMode: theme.isEmpty ? ThemeMode.system : theme.first,
      animationSpeed: speed.clamp(0.5, 4.0).toDouble(),
      hapticFeedback: json['hapticFeedback'] as bool? ?? true,
      openScannerByDefault: json['openScannerByDefault'] as bool? ?? false,
    );
  }

  Map<String, Object?> toJson() => {
        'themeMode': themeMode.name,
        'animationSpeed': animationSpeed,
        'hapticFeedback': hapticFeedback,
        'openScannerByDefault': openScannerByDefault,
      };
}
