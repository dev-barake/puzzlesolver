import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/controllers/app_controller.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final AppController controller = Get.find<AppController>();
  double? _animationSpeedDraft;

  Future<void> _runSetting(
    BuildContext context,
    Future<void> Function() update,
  ) async {
    try {
      await update();
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save setting: $error')),
        );
      }
    }
  }

  Future<void> _clearStorage(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear local puzzle data?'),
        content: const Text(
          'This deletes saved puzzle history, retained originals, and cached '
          'puzzle images. '
          'Your preferences will be kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear data'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await controller.clearPuzzleData();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Local puzzle data cleared.')),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not clear local data: $error')),
        );
      }
    }
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Appearance', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Obx(
            () => SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(
                  value: ThemeMode.system,
                  icon: Icon(Icons.settings_suggest_outlined),
                  label: Text('System'),
                ),
                ButtonSegment(
                  value: ThemeMode.light,
                  icon: Icon(Icons.light_mode_outlined),
                  label: Text('Light'),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  icon: Icon(Icons.dark_mode_outlined),
                  label: Text('Dark'),
                ),
              ],
              selected: {controller.themeMode.value},
              onSelectionChanged: (selection) => _runSetting(
                context,
                () => controller.setThemeMode(selection.first),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Solving experience',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Obx(
            () => Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.speed_rounded),
                  title: const Text('Default animation speed'),
                  subtitle: Slider(
                    min: 0.5,
                    max: 4,
                    divisions: 7,
                    label:
                        '${(_animationSpeedDraft ?? controller.animationSpeed.value).toStringAsFixed(1)}×',
                    value:
                        _animationSpeedDraft ?? controller.animationSpeed.value,
                    onChanged: (value) =>
                        setState(() => _animationSpeedDraft = value),
                    onChangeEnd: (value) {
                      setState(() => _animationSpeedDraft = null);
                      _runSetting(
                        context,
                        () => controller.setAnimationSpeed(value),
                      );
                    },
                  ),
                  trailing: Text(
                    '${controller.animationSpeed.value.toStringAsFixed(1)}×',
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.vibration_rounded),
                  title: const Text('Haptic feedback'),
                  subtitle: const Text('Vibrate on step navigation'),
                  value: controller.hapticFeedback.value,
                  onChanged: (value) => _runSetting(
                    context,
                    () => controller.setHapticFeedback(value),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.document_scanner_outlined),
                  title: const Text('Open scanner on launch'),
                  subtitle: const Text('Otherwise, show sample puzzles first'),
                  value: controller.openScannerByDefault.value,
                  onChanged: (value) => _runSetting(
                    context,
                    () => controller.setOpenScannerByDefault(value),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 32),
          Obx(
            () => controller.preferencesError.value == null
                ? const SizedBox.shrink()
                : ListTile(
                    leading: const Icon(Icons.error_outline),
                    title: const Text('Preference storage issue'),
                    subtitle: Text(controller.preferencesError.value!),
                    textColor: Theme.of(context).colorScheme.error,
                  ),
          ),
          Obx(() {
            controller.historyRevision.value;
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.storage_rounded),
              title: const Text('Local storage'),
              subtitle: FutureBuilder<int>(
                future: controller.localStorageBytes(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Text('Storage size unavailable: ${snapshot.error}');
                  }
                  if (!snapshot.hasData) return const Text('Calculating…');
                  return Text(
                    '${_formatBytes(snapshot.data!)} used for preferences, history, and retained images',
                  );
                },
              ),
            );
          }),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.delete_outline_rounded),
            title: const Text('Clear local puzzle data'),
            subtitle: const Text(
              'Remove saved history, retained originals, and cached images',
            ),
            onTap: () => _clearStorage(context),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text('Privacy'),
            subtitle: const Text('Offline processing; no accounts or uploads'),
            onTap: () => _showInfo(
              context,
              'Privacy',
              'Puzzle images, reconstructed grids, solving results, and '
                  'preferences are stored locally in the app’s private Android '
                  'storage. Puzzle recognition and solving run on this device. '
                  'The app does not upload puzzle data or require an account.',
            ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.info_outline_rounded),
            title: const Text('About PuzzleVision'),
            subtitle: const Text('Offline Sudoku and Word Search solver'),
            onTap: () => _showInfo(
              context,
              'PuzzleVision',
              'An offline puzzle recognition, solving, and replay app for '
                  'Sudoku and Word Search.',
            ),
          ),
        ],
      ),
    );
  }

  void _showInfo(BuildContext context, String title, String message) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}
