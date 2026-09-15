/// Local-only file helpers (save/open via app documents directory; never
/// network). Used by report CSV export and backup files.
library;

import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Save [content] to the app documents dir; returns the path or null on error.
Future<String?> saveLocalText(String fileName, String content) async {
  try {
    final dir = await getApplicationDocumentsDirectory();
    final f = File('${dir.path}/$fileName');
    await f.writeAsString(content);
    return f.path;
  } catch (_) {
    return null;
  }
}

/// Read text file from the app documents directory.
Future<String?> readLocalText(String fileName) async {
  try {
    final dir = await getApplicationDocumentsDirectory();
    final f = File('${dir.path}/$fileName');
    if (await f.exists()) return await f.readAsString();
    return null;
  } catch (_) {
    return null;
  }
}

/// List backup files (*.roozehyarbackup) in documents dir.
Future<List<String>> listBackupFiles() async {
  try {
    final dir = await getApplicationDocumentsDirectory();
    final entities = await dir.list().toList();
    return entities
        .whereType<File>()
        .where((f) => f.path.endsWith('.roozehyarbackup'))
        .map((f) => f.uri.pathSegments.last)
        .toList();
  } catch (_) {
    return const [];
  }
}
