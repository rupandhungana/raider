import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// A small key-value store of JSON documents. Reads are synchronous so
/// repositories can load their state as they're created.
abstract interface class LocalStore {
  Object? read(String key);
  void write(String key, Object? value);
  void delete(String key);
}

/// One JSON file per key in the app's Application Support folder, which iOS
/// backs up but doesn't show to the user.
class FileLocalStore implements LocalStore {
  FileLocalStore._(this._dir);

  final Directory _dir;

  static Future<FileLocalStore> open() async {
    final base = await getApplicationSupportDirectory();
    final dir = Directory('${base.path}/raider');
    await dir.create(recursive: true);
    return FileLocalStore._(dir);
  }

  File _file(String key) => File('${_dir.path}/${key.replaceAll(RegExp(r'[^A-Za-z0-9_.-]'), '_')}.json');

  @override
  Object? read(String key) {
    final file = _file(key);
    try {
      return file.existsSync() ? jsonDecode(file.readAsStringSync()) : null;
    } on FormatException {
      return null;
    }
  }

  @override
  void write(String key, Object? value) {
    // Write beside the old file, then swap, so a crash mid-write never leaves half a file.
    final file = _file(key);
    final temp = File('${file.path}.tmp')..writeAsStringSync(jsonEncode(value), flush: true);
    temp.renameSync(file.path);
  }

  @override
  void delete(String key) {
    final file = _file(key);
    if (file.existsSync()) file.deleteSync();
  }
}

/// Keeps everything in memory, for tests.
class MemoryLocalStore implements LocalStore {
  final Map<String, String> _values = {};

  @override
  Object? read(String key) => _values[key] == null ? null : jsonDecode(_values[key]!);

  @override
  void write(String key, Object? value) => _values[key] = jsonEncode(value);

  @override
  void delete(String key) => _values.remove(key);
}
