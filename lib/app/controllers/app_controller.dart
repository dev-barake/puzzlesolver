import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/services/local_file_store.dart';
import '../../features/history/services/history_repository.dart';
import '../models/app_preferences.dart';
import '../services/preferences_repository.dart';

class AppController extends GetxController {
  AppController(
    this._preferencesRepository,
    this._historyRepository,
    this._localFileStore,
  );

  final PreferencesRepository _preferencesRepository;
  final HistoryRepository _historyRepository;
  final LocalFileStore _localFileStore;

  final RxInt selectedIndex = 0.obs;
  final RxInt historyRevision = 0.obs;
  final RxnString historyFilter = RxnString();
  final RxString historyQuery = ''.obs;
  final RxnString pendingImageAcquisition = RxnString();
  final Rx<ThemeMode> themeMode = ThemeMode.system.obs;
  final RxDouble animationSpeed = 1.0.obs;
  final RxBool hapticFeedback = true.obs;
  final RxBool openScannerByDefault = false.obs;
  final RxnString preferencesError = RxnString();

  @override
  void onInit() {
    super.onInit();
    _loadPreferences();
  }

  void selectTab(int index) {
    selectedIndex.value = index;
  }

  void requestImageAcquisition(String method) {
    if (method != 'captureImage' && method != 'pickImage') {
      throw ArgumentError.value(method, 'method', 'Unsupported image source.');
    }
    selectedIndex.value = 1;
    pendingImageAcquisition.value = method;
  }

  Future<void> setThemeMode(ThemeMode value) async {
    final previous = themeMode.value;
    themeMode.value = value;
    Get.changeThemeMode(value);
    await _savePreferences(
      AppPreferences(
        themeMode: value,
        animationSpeed: animationSpeed.value,
        hapticFeedback: hapticFeedback.value,
        openScannerByDefault: openScannerByDefault.value,
      ),
      () {
        themeMode.value = previous;
        Get.changeThemeMode(previous);
      },
    );
  }

  Future<void> setAnimationSpeed(double value) async {
    final previous = animationSpeed.value;
    animationSpeed.value = value;
    await _savePreferences(
      AppPreferences(
        themeMode: themeMode.value,
        animationSpeed: value,
        hapticFeedback: hapticFeedback.value,
        openScannerByDefault: openScannerByDefault.value,
      ),
      () => animationSpeed.value = previous,
    );
  }

  Future<void> setHapticFeedback(bool value) async {
    final previous = hapticFeedback.value;
    hapticFeedback.value = value;
    await _savePreferences(
      AppPreferences(
        themeMode: themeMode.value,
        animationSpeed: animationSpeed.value,
        hapticFeedback: value,
        openScannerByDefault: openScannerByDefault.value,
      ),
      () => hapticFeedback.value = previous,
    );
  }

  Future<void> setOpenScannerByDefault(bool value) async {
    final previous = openScannerByDefault.value;
    openScannerByDefault.value = value;
    await _savePreferences(
      AppPreferences(
        themeMode: themeMode.value,
        animationSpeed: animationSpeed.value,
        hapticFeedback: hapticFeedback.value,
        openScannerByDefault: value,
      ),
      () => openScannerByDefault.value = previous,
    );
  }

  Future<void> saveHistoryRecord(Future<void> Function() save) async {
    await save();
    historyRevision.value++;
  }

  Future<void> deleteHistoryRecord(String id) async {
    await _historyRepository.delete(id);
    historyRevision.value++;
  }

  Future<void> clearPuzzleData() async {
    await _historyRepository.clear();
    await _localFileStore.clearPuzzleData();
    historyRevision.value++;
  }

  Future<int> localStorageBytes() => _localFileStore.storedBytes();

  Future<void> _loadPreferences() async {
    try {
      final preferences = await _preferencesRepository.load();
      themeMode.value = preferences.themeMode;
      animationSpeed.value = preferences.animationSpeed;
      hapticFeedback.value = preferences.hapticFeedback;
      openScannerByDefault.value = preferences.openScannerByDefault;
      Get.changeThemeMode(preferences.themeMode);
      if (preferences.openScannerByDefault) selectedIndex.value = 1;
    } catch (error) {
      preferencesError.value = 'Could not load preferences: $error';
    }
  }

  Future<void> _savePreferences(
    AppPreferences value,
    VoidCallback rollback,
  ) async {
    try {
      await _preferencesRepository.save(value);
      preferencesError.value = null;
    } catch (error) {
      rollback();
      preferencesError.value = 'Could not save preferences: $error';
      rethrow;
    }
  }
}
