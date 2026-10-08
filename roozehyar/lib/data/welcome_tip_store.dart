import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'store.dart';

class WelcomeTipHistory {
  const WelcomeTipHistory({
    this.motivation = const [],
    this.science = const [],
  });

  final List<String> motivation;
  final List<String> science;

  Map<String, dynamic> toJson() => {
    'version': 1,
    'motivation': motivation,
    'science': science,
  };
}

/// Tip rotation has its own small file; it never touches profile or access data.
class WelcomeTipStore {
  WelcomeTipStore({Directory? directory})
    : _directory = directory ?? Store.dirOverride;

  Directory? _directory;

  Future<File> _file() async {
    final directory = _directory ??= await getApplicationDocumentsDirectory();
    return File('${directory.path}/fastino.welcome-tips.v1.json');
  }

  Future<WelcomeTipHistory> load() async {
    try {
      final file = await _file();
      if (!await file.exists()) return const WelcomeTipHistory();
      final value = jsonDecode(await file.readAsString());
      if (value is! Map<String, dynamic> || value['version'] != 1) {
        return const WelcomeTipHistory();
      }
      List<String> ids(String key) => value[key] is List
          ? (value[key] as List).whereType<String>().take(500).toList()
          : const [];
      return WelcomeTipHistory(
        motivation: ids('motivation'),
        science: ids('science'),
      );
    } on FileSystemException {
      return const WelcomeTipHistory();
    } on FormatException {
      return const WelcomeTipHistory();
    }
  }

  Future<void> save(WelcomeTipHistory history) async {
    final file = await _file();
    await file.parent.create(recursive: true);
    final temporary = File('${file.path}.tmp');
    await temporary.writeAsString(jsonEncode(history.toJson()), flush: true);
    await temporary.rename(file.path);
  }
}
