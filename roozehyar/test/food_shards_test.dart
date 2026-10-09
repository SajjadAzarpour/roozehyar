// Dataset validation for the bundled JSON shards + the merged DB the app
// actually consumes (spec §5.4/§12): unique ids, sane macros, valid units,
// and Persian parsing of new regional foods.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/persian/fa.dart';
import 'package:roozehyar/core/ui/theme.dart';
import 'package:roozehyar/data/food_db.dart';
import 'package:roozehyar/data/food_shards.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/domain/parser/food_parser.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('food shards', () {
    test('every shard loads and parses', () async {
      final shards = await loadFoodShards();
      expect(
        shards.length,
        greaterThanOrEqualTo(130),
        reason: 'shard expansion lost entries',
      );
      expect(
        shards.map((f) => f.id),
        everyElement(isNot(contains(' '))),
        reason: 'ids must be kebab-case',
      );
    });

    test('merged DB (core + shards) passes dataset validation', () async {
      final foods = await Store.loadFoods();
      expect(
        foods.length,
        greaterThanOrEqualTo(280),
        reason: 'core + shards should reach ~300 foods',
      );
      expect(validateFoods(foods, servingUnits), isEmpty);
    });

    test(
      'shard food images follow the food_<id> convention and exist',
      () async {
        final shards = await loadFoodShards();
        for (final f in shards) {
          if (f.image == null) {
            continue; // tile not generated yet — fallback icon
          }
          expect(f.image, 'food_${f.id.replaceAll('-', '_')}', reason: f.id);
          expect(File(Assets.img(f.image!)).existsSync(), isTrue, reason: f.id);
        }
        expect(
          shards.where((f) => f.image != null).length,
          greaterThanOrEqualTo(140),
          reason: 'the generated tile batch went missing',
        );
      },
    );

    test('regional cuisines now covered', () async {
      final foods = await Store.loadFoods();
      final regions = foods.map((f) => f.region ?? '').join(' | ');
      for (final r in ['جنوب', 'اصفهان', 'شیراز', 'لرستان', 'خراسان']) {
        expect(regions, contains(r), reason: 'missing regional coverage: $r');
      }
    });
  });

  group('parser sees expanded dataset', () {
    test('قلیه ماهی parses to the southern stew', () async {
      final foods = await Store.loadFoods();
      final hits = searchFoods(Fa.normalize('قلیه ماهی'), foods);
      expect(hits.first.id, 'ghalieh-mahi');
      final parsed = parseFoodText('یه بشقاب قلیه ماهی', foods, servingUnits);
      expect(parsed.matches.map((m) => m.food.id), contains('ghalieh-mahi'));
    });

    test('بریان finds the Isfahani kebab', () async {
      final foods = await Store.loadFoods();
      final hits = searchFoods(Fa.normalize('بریون'), foods);
      expect(hits.map((e) => e.id), contains('beryan'));
    });

    test(
      'کوفته تبریزی still resolves to the core food in the merged DB',
      () async {
        final foods = await Store.loadFoods();
        final hits = searchFoods(Fa.normalize('کوفته تبریزی'), foods);
        expect(hits.map((e) => e.id), contains('koofteh'));
      },
    );

    test(
      'core foods still win alias collisions (first-wins preserved)',
      () async {
        final foods = await Store.loadFoods();
        final hits = searchFoods(Fa.normalize('قورمه سبزی'), foods);
        expect(hits.first.id, 'ghormeh-sabzi');
      },
    );
  });
}
