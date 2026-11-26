import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

class LocalFileStore {
  static const _channel = MethodChannel('puzzlevision/scanner');

  Future<Directory> _appDirectory() async {
    final path = await _channel.invokeMethod<String>('getPuzzleVisionDataPath');
    if (path == null || path.isEmpty) {
      throw const FileSystemException('Android did not return an app data path.');
    }
    final directory = Directory(path);
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    return directory;
  }

  Future<Map<String, dynamic>?> readJson(String fileName) async {
    final file = File('${(await _appDirectory()).path}/$fileName');
    if (!await file.exists()) return null;
    final decoded = jsonDecode(await file.readAsString());
    if (decoded is! Map<String, dynamic>) {
      throw FormatException('$fileName does not contain a JSON object.');
    }
    return decoded;
  }

  Future<void> writeJson(String fileName, Map<String, Object?> value) async {
    final directory = await _appDirectory();
    final file = File('${directory.path}/$fileName');
    final temporary = File('${directory.path}/$fileName.tmp');
    await temporary.writeAsString(jsonEncode(value), flush: true);
    await temporary.rename(file.path);
  }

  Future<int> storedBytes() async {
    final directory = await _appDirectory();
    var total = 0;
    await for (final entity in directory.list(recursive: true, followLinks: false)) {
      if (entity is File) total += await entity.length();
    }
    return total;
  }

  Future<String> retainPuzzleImage(String path, String id) async {
    final retainedPath = await _channel.invokeMethod<String>(
      'retainPuzzleImage',
      {'path': path, 'id': id},
    );
    if (retainedPath == null || retainedPath.isEmpty) {
      throw const FileSystemException('The puzzle image was not retained.');
    }
    return retainedPath;
  }

  Future<void> deletePuzzleImage(String path) =>
      _channel.invokeMethod<void>('deletePuzzleImage', {'path': path});

  Future<void> clearPuzzleData() async {
    final directory = await _appDirectory();
    final historyFile = File('${directory.path}/history.json');
    final temporary = File('${directory.path}/history.json.tmp');
    if (await historyFile.exists()) await historyFile.delete();
    if (await temporary.exists()) await temporary.delete();
    await _channel.invokeMethod<void>('clearPuzzleImagesAndCache');
  }
}
