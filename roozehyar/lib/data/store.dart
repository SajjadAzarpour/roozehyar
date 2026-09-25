/// Simple device-local persistence.
///
/// The whole AppData blob is stored as one plain JSON file in the app
/// documents directory. No backup, migration, or encryption feature is used.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';

import '../data/food_db.dart';
import '../data/food_shards.dart';
import '../data/models.dart';
import '../domain/food/food.dart';

/// Device-local persistence: a single plain JSON file inside the app
/// documents directory.
class Store {
  /// Injectable base directory (used by tests to point at a temp folder).
  static Directory? dirOverride;

  /// All file mutations (save/erase) run through one static queue so
  /// concurrent callers can never interleave writes to the data file.
  static Future<void> _queue = Future<void>.value();
  static Future<T> _serialized<T>(Future<T> Function() op) {
    final result = _queue.then((_) => op());
    _queue = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  static Future<Directory> _dir() async =>
      dirOverride ?? await getApplicationDocumentsDirectory();

  static Future<File> _dataFile() async {
    final d = await _dir();
    return File('${d.path}/roozehyar.data.v1.json');
  }

  Future<AppData> load() async {
    final f = await _dataFile();
    final main = await _tryParse(f);
    if (main != null) return main;
    return AppData.initial();
  }

  Future<AppData?> _tryParse(File f) async {
    if (!await f.exists()) return null;
    final bytes = await f.readAsBytes();
    if (bytes.isEmpty) return null;
    return _parseJson(utf8.decode(bytes, allowMalformed: true));
  }

  AppData? _parseJson(String value) {
    try {
      if (value.trim().isEmpty) return null;
      return AppData.fromJson(jsonDecode(value) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> save(AppData d) => _serialized(() async {
    final f = await _dataFile();
    await _writeJsonAtomically(f, jsonEncode(d.toJson()));
  });

  static Future<void> _writeJsonAtomically(File file, String json) async {
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(json, flush: true);
    await temp.rename(file.path);
  }

  Future<void> eraseAll() => _serialized(() async {
    final f = await _dataFile();
    for (final path in ['${f.path}.tmp', f.path]) {
      final file = File(path);
      if (await file.exists()) await file.delete();
    }
  });

  /// Bundled food DB: curated Dart core + JSON shard extensions, hydrated
  /// once. In production this is SQLite FTS5; the MVP keeps the bundled list
  /// in memory (same offline guarantee). Shard failures degrade to the core.
  static Future<List<Food>> loadFoods() async {
    try {
      return [...bundledFoods, ...await loadFoodShards()];
    } catch (_) {
      return bundledFoods;
    }
  }
}

/// Offline learning content (Persian lessons).
Future<List<({String title, String body, String foodHint})>>
loadLessons() async {
  final raw = await rootBundle.loadString('assets/data/lessons.json');
  final list = jsonDecode(raw) as List;
  return list
      .map(
        (e) => (
          title: e['title'] as String,
          body: e['body'] as String,
          foodHint: e['foodHint'] as String,
        ),
      )
      .toList();
}
