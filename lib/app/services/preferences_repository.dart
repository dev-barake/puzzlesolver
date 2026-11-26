import '../../core/services/local_file_store.dart';
import '../models/app_preferences.dart';

class PreferencesRepository {
  PreferencesRepository({LocalFileStore? store}) : _store = store ?? LocalFileStore();

  static const _fileName = 'settings.json';
  final LocalFileStore _store;

  Future<AppPreferences> load() async {
    final data = await _store.readJson(_fileName);
    if (data == null) return const AppPreferences();
    if (data['schemaVersion'] != 1) {
      throw FormatException(
        'Unsupported settings schema version: ${data['schemaVersion']}.',
      );
    }
    return AppPreferences.fromJson(data);
  }

  Future<void> save(AppPreferences preferences) =>
      _store.writeJson(_fileName, {
        'schemaVersion': 1,
        ...preferences.toJson(),
      });
}
