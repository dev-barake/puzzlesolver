import '../../../core/services/local_file_store.dart';
import '../models/history_record.dart';

class HistoryRepository {
  HistoryRepository({LocalFileStore? store})
    : _store = store ?? LocalFileStore();

  static const _fileName = 'history.json';
  final LocalFileStore _store;

  Future<List<HistoryRecord>> load() async {
    final data = await _store.readJson(_fileName);
    if (data == null) return const [];
    final version = data['schemaVersion'];
    if (version != 1) {
      throw FormatException(
        'Unsupported puzzle history schema version: $version.',
      );
    }
    final rawRecords = data['records'];
    if (rawRecords is! List) {
      throw const FormatException('Puzzle history is not a valid record list.');
    }
    return List<HistoryRecord>.unmodifiable(
      rawRecords.map((record) {
        if (record is! Map<String, dynamic>) {
          throw const FormatException(
            'Puzzle history contains an invalid entry.',
          );
        }
        return HistoryRecord.fromJson(record);
      }),
    );
  }

  Future<void> save(HistoryRecord record) async {
    final records = (await load())
        .where((existing) => existing.id != record.id)
        .toList(growable: true);
    records.insert(0, record);
    await _write(records);
  }

  Future<void> delete(String id) async {
    final existing = await load();
    HistoryRecord? record;
    for (final item in existing) {
      if (item.id == id) {
        record = item;
        break;
      }
    }
    final records = existing
        .where((record) => record.id != id)
        .toList(growable: false);
    await _write(records);
    if (record?.originalImagePath case final path?) {
      await _store.deletePuzzleImage(path);
    }
  }

  Future<void> clear() async {
    final records = await load();
    await _write(const []);
    for (final record in records) {
      if (record.originalImagePath case final path?) {
        await _store.deletePuzzleImage(path);
      }
    }
  }

  Future<void> _write(List<HistoryRecord> records) {
    return _store.writeJson(_fileName, {
      'schemaVersion': 1,
      'records': records.map((record) => record.toJson()).toList(),
    });
  }
}
