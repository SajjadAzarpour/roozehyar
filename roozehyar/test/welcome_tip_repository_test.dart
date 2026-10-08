import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/data/welcome_tip_store.dart';
import 'package:roozehyar/domain/welcome/welcome_tip.dart';
import 'package:roozehyar/domain/welcome/welcome_tip_repository.dart';

WelcomeTipCatalog _catalog({int count = 8}) => WelcomeTipCatalog(
  motivation: [
    for (var i = 0; i < count; i++)
      WelcomeTip(id: 'm$i', category: 'آرامش', text: 'انگیزه آزمایشی $i'),
  ],
  science: [
    for (var i = 0; i < count; i++)
      WelcomeTip(
        id: 's$i',
        category: 'تغذیه',
        text: 'نکته آزمایشی $i',
        sourceId: 'source',
      ),
  ],
  sources: const [
    WelcomeTipSource(
      id: 'source',
      titleFa: 'سازمان جهانی بهداشت',
      url: 'https://www.who.int/news-room/fact-sheets/detail/healthy-diet',
    ),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  setUp(() => directory = Directory.systemTemp.createTempSync('fastino_tips_'));
  tearDown(() => directory.deleteSync(recursive: true));

  WelcomeTipRepository repository({int seed = 3, WelcomeTipStore? store}) =>
      WelcomeTipRepository(
        catalog: _catalog(),
        store: store ?? WelcomeTipStore(directory: directory),
        random: Random(seed),
      );

  test(
    'random cycles exhaust both banks and avoid the previous last tip',
    () async {
      final repo = repository();
      final pairs = <WelcomeTipPair>[];
      for (var i = 0; i < 24; i++) {
        pairs.add(await repo.nextPair());
      }
      for (var start = 0; start < pairs.length; start += 8) {
        final cycle = pairs.skip(start).take(8);
        expect(cycle.map((pair) => pair.motivation.id).toSet(), hasLength(8));
        expect(cycle.map((pair) => pair.science.id).toSet(), hasLength(8));
      }
      for (final boundary in [8, 16]) {
        expect(
          pairs[boundary].motivation.id,
          isNot(pairs[boundary - 1].motivation.id),
        );
        expect(
          pairs[boundary].science.id,
          isNot(pairs[boundary - 1].science.id),
        );
      }
      expect(pairs.first.source.id, pairs.first.science.sourceId);
      expect(
        pairs.take(8).map((pair) => pair.motivation.id).toList(),
        isNot(List.generate(8, (index) => 'm$index')),
      );
    },
  );

  test('restarting continues the persisted random cycle', () async {
    final first = await repository().nextPair();
    final second = await repository().nextPair();
    expect(second.motivation.id, isNot(first.motivation.id));
    expect(second.science.id, isNot(first.science.id));
    final saved = await WelcomeTipStore(directory: directory).load();
    expect(saved.motivation, hasLength(2));
    expect(saved.science, hasLength(2));
  });

  test(
    'concurrent entry requests are serialized without repeating tips',
    () async {
      final repo = repository();
      final pairs = await Future.wait(List.generate(8, (_) => repo.nextPair()));
      expect(pairs.map((pair) => pair.motivation.id).toSet(), hasLength(8));
      expect(pairs.map((pair) => pair.science.id).toSet(), hasLength(8));
      await repo.flush();
      final saved = await WelcomeTipStore(directory: directory).load();
      expect(saved.science, hasLength(8));
    },
  );

  test('malformed or outdated history does not block a new pair', () async {
    final file = File('${directory.path}/fastino.welcome-tips.v1.json');
    await file.writeAsString('{broken');
    expect(await repository().nextPair(), isA<WelcomeTipPair>());
    await file.writeAsString(
      jsonEncode({
        'version': 1,
        'motivation': ['missing', 'm0', 'm0'],
        'science': 99,
      }),
    );
    final next = await repository().nextPair();
    expect(next.motivation.id, isNot('m0'));
    final saved = await WelcomeTipStore(directory: directory).load();
    expect(saved.motivation.toSet(), hasLength(2));
    expect(saved.science, hasLength(1));
  });

  test(
    'failed history saves keep content and in-process rotation available',
    () async {
      final repo = repository(store: _UnavailableHistory());
      final first = await repo.nextPair();
      final second = await repo.nextPair();
      expect(second.motivation.id, isNot(first.motivation.id));
      expect(second.science.id, isNot(first.science.id));
    },
  );

  test('catalog rejects duplicate content and missing scientific sources', () {
    final original = _catalog();
    expect(
      () => WelcomeTipCatalog(
        motivation: [original.motivation.first, original.motivation.first],
        science: original.science,
        sources: original.sources.values.toList(),
      ),
      throwsFormatException,
    );
    expect(
      () => WelcomeTipCatalog(
        motivation: original.motivation,
        science: original.science,
        sources: const [],
      ),
      throwsFormatException,
    );
    expect(
      () => WelcomeTipSource.fromJson({
        'id': 'bad',
        'titleFa': 'منبع',
        'url': 'javascript:alert(1)',
      }),
      throwsFormatException,
    );
  });

  test(
    'shipped bank contains 500 tips per category with source attribution',
    () async {
      final catalog = await WelcomeTipCatalog.load();
      expect(catalog.motivation, hasLength(500));
      expect(catalog.science, hasLength(500));
      expect(catalog.motivation.map((tip) => tip.text).toSet(), hasLength(500));
      expect(catalog.science.map((tip) => tip.text).toSet(), hasLength(500));
      for (final tip in catalog.science) {
        expect(catalog.sources.containsKey(tip.sourceId), isTrue);
        expect(tip.text.length, greaterThanOrEqualTo(30));
        expect(tip.text.contains('�'), isFalse);
      }
    },
  );
}

class _UnavailableHistory extends WelcomeTipStore {
  @override
  Future<WelcomeTipHistory> load() async => const WelcomeTipHistory();

  @override
  Future<void> save(WelcomeTipHistory history) async =>
      throw const FileSystemException('Simulated write failure');
}
