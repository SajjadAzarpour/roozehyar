/// Device-local persistence + encrypted backup/restore (spec §2, §10).
/// The whole AppData blob is stored as a single JSON file in the app
/// documents dir; backups are AES-256-CBC (password-derived key via
/// PBKDF2-SHA256) written to a `.roozehyarbackup` file chosen by the user.
/// No networking anywhere.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';

import '../data/food_db.dart';
import '../data/models.dart';
import '../domain/food/food.dart';

const backupMagic = 'RZYB1'; // file header for .roozehyarbackup

/// Device-local persistence: a single JSON file inside the app documents
/// directory. No networking, no third-party storage plugin on Android —
/// the file layer keeps the offline guarantee provable and the dependency
/// graph free of androidx artifacts.
class Store {
  /// Injectable base directory (used by tests to point at a temp folder).
  static Directory? dirOverride;

  static Future<Directory> _dir() async =>
      dirOverride ?? await getApplicationDocumentsDirectory();

  static Future<File> _dataFile() async {
    final d = await _dir();
    return File('${d.path}/roozehyar.data.v1.json');
  }

  Future<AppData> load() async {
    try {
      final f = await _dataFile();
      if (!await f.exists()) return AppData.initial();
      return AppData.fromJson(jsonDecode(await f.readAsString()) as Map<String, dynamic>);
    } catch (_) {
      return AppData.initial();
    }
  }

  Future<void> save(AppData d) async {
    final f = await _dataFile();
    await f.writeAsString(jsonEncode(d.toJson()));
  }

  Future<void> eraseAll() async {
    try {
      final f = await _dataFile();
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  /// Bundled food DB, hydrated once. In production this is SQLite FTS5; the
  /// MVP keeps the bundled list in memory (same offline guarantee).
  static Future<List<Food>> loadFoods() async => bundledFoods;
}

/// Encrypted backup codec.
class BackupCodec {
  static final _rng = Random.secure();

  static Uint8List _randomBytes(int n) =>
      Uint8List.fromList(List.generate(n, (_) => _rng.nextInt(256)));

  static Uint8List _pbkdf2(String password, Uint8List salt) {
    final hmac = Hmac(sha256, utf8.encode(password));
    const iterations = 120000;
    final out = Uint8List(48);
    var offset = 0;
    for (var block = 1; offset < 48; block++) {
      final u = Uint8List.fromList(hmac.convert([...salt, block & 0xff, (block >> 8) & 0xff, (block >> 16) & 0xff, (block >> 24) & 0xff]).bytes);
      final t = Uint8List.fromList(u);
      for (var i = 1; i < iterations; i++) {
        final next = hmac.convert(u).bytes;
        for (var j = 0; j < t.length; j++) {
          t[j] ^= next[j];
          u[j] = next[j];
        }
      }
      final take = (48 - offset) < t.length ? (48 - offset) : t.length;
      out.setRange(offset, offset + take, t);
      offset += take;
    }
    return out;
  }

  static String export(AppData data, String password) {
    final salt = _randomBytes(16);
    final iv = _randomBytes(16);
    final key = _pbkdf2(password, salt);
    final plain = utf8.encode(jsonEncode(data.toJson()));
    final encrypter = enc.Encrypter(enc.AES(
      enc.Key(Uint8List.fromList(key.sublist(0, 32))),
      mode: enc.AESMode.cbc,
    ));
    final encrypted = encrypter.encryptBytes(plain, iv: enc.IV(iv));
    final payload = {
      'magic': backupMagic,
      'v': 1,
      'salt': base64Encode(salt),
      'iv': base64Encode(iv),
      'hmac': base64Encode(
          Hmac(sha256, Uint8List.fromList(key.sublist(32))).convert(encrypted.bytes).bytes),
      'ct': base64Encode(encrypted.bytes),
    };
    return base64Encode(utf8.encode(jsonEncode(payload)));
  }

  static ({AppData data, int schemaVersion})? import(
      String fileContents, String password) {
    try {
      final j = jsonDecode(utf8.decode(base64Decode(fileContents.trim())))
          as Map<String, dynamic>;
      if (j['magic'] != backupMagic) return null;
      final salt = base64Decode(j['salt'] as String);
      final iv = base64Decode(j['iv'] as String);
      final ct = base64Decode(j['ct'] as String);
      final wantMac = base64Decode(j['hmac'] as String);
      final key = _pbkdf2(password, salt);
      final mac =
          Hmac(sha256, Uint8List.fromList(key.sublist(32))).convert(ct).bytes;
      if (mac.length != wantMac.length) return null;
      var diff = 0;
      for (var i = 0; i < mac.length; i++) {
        diff |= mac[i] ^ wantMac[i];
      }
      if (diff != 0) return null; // wrong password or tampered file
      final encrypter = enc.Encrypter(enc.AES(
        enc.Key(Uint8List.fromList(key.sublist(0, 32))),
        mode: enc.AESMode.cbc,
      ));
      final plain = encrypter.decryptBytes(enc.Encrypted(ct), iv: enc.IV(iv));
      final map = jsonDecode(utf8.decode(plain)) as Map<String, dynamic>;
      return (
        data: AppData.fromJson(map),
        schemaVersion: map['schemaVersion'] as int? ?? 1
      );
    } catch (_) {
      return null;
    }
  }
}

/// Offline learning content (Persian lessons).
Future<List<({String title, String body, String foodHint})>> loadLessons() async {
  final raw = await rootBundle.loadString('assets/data/lessons.json');
  final list = jsonDecode(raw) as List;
  return list
      .map((e) => (
            title: e['title'] as String,
            body: e['body'] as String,
            foodHint: e['foodHint'] as String,
          ))
      .toList();
}
