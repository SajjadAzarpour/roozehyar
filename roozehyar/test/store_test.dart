import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/data/models.dart';
import 'package:roozehyar/data/store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('roozehyar-store');
    Store.dirOverride = tmp;
  });

  tearDown(() async {
    Store.dirOverride = null;
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  test('store save/load round trip preserves data', () async {
    final store = Store();
    await store.save(AppData.initial().copyWith(onboarded: true, xp: 99));
    final loaded = await store.load();
    expect(loaded.onboarded, isTrue);
    expect(loaded.xp, 99);

    final raw = await File('${tmp.path}/roozehyar.data.v1.json').readAsString();
    expect(jsonDecode(raw), isA<Map<String, dynamic>>());
  });

  test('concurrent saves are serialized', () async {
    await Future.wait([
      for (var i = 1; i <= 25; i++)
        Store().save(AppData.initial().copyWith(xp: i)),
    ]);
    final loaded = await Store().load();
    expect(loaded.xp, 25);
  });

  test('invalid local data falls back to initial state', () async {
    await File(
      '${tmp.path}/roozehyar.data.v1.json',
    ).writeAsString('{broken json');
    expect((await Store().load()).xp, 0);
  });

  test('eraseAll removes the local data file', () async {
    final store = Store();
    await store.save(AppData.initial().copyWith(xp: 5));
    await store.eraseAll();
    expect(await File('${tmp.path}/roozehyar.data.v1.json').exists(), isFalse);
    expect((await store.load()).xp, 0);
  });
}
