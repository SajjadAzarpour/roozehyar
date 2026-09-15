// Backup encryption round-trip + wrong-password rejection (spec §2, §10).
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/data/models.dart';
import 'package:roozehyar/data/store.dart';
import 'dart:io';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('rz'));

  test('export → import round trip preserves data', () {
    final data = AppData.initial().copyWith(onboarded: true);
    final blob = BackupCodec.export(data, 'salam-1405');
    final res = BackupCodec.import(blob, 'salam-1405');
    expect(res, isNotNull);
    expect(res!.data.onboarded, isTrue);
    expect(res.data.schemaVersion, appSchemaVersion);
  });

  test('wrong password cannot open backup', () {
    final blob = BackupCodec.export(AppData.initial(), 'right-pass');
    expect(BackupCodec.import(blob, 'wrong-pass'), isNull);
  });

  test('tampered file rejected (HMAC check)', () {
    final blob = BackupCodec.export(AppData.initial(), 'pass1234');
    final arr = blob.split('');
    arr[arr.length - 10] = arr[arr.length - 10] == 'A' ? 'B' : 'A';
    expect(BackupCodec.import(arr.join(), 'pass1234'), isNull);
  });

  test('store save/load round trip', () async {
    Store.dirOverride = tmp;
    final store = Store();
    await store.save(AppData.initial().copyWith(onboarded: true, xp: 99));
    final loaded = await store.load();
    expect(loaded.onboarded, isTrue);
    expect(loaded.xp, 99);
  });
}
