/// Local-only file helpers for report CSV export. No network access.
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
