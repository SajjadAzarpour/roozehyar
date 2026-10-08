import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/persian/fa.dart';
import 'package:roozehyar/data/food_db.dart';
import 'package:roozehyar/domain/food/food.dart';
import 'package:roozehyar/domain/parser/food_suggestions.dart';

void main() {
  final index = FoodSuggestionIndex(bundledFoods);

  test('one-letter typing suggests food prefixes without fuzzy noise', () {
    final hits = index.search('ق');
    expect(hits, isNotEmpty);
    for (final food in hits) {
      expect(
        [food.nameFa, ...food.aliases].any(
          (name) => Fa.normalize(
            name,
          ).split(RegExp(r'[\s()،/]+')).any((word) => word.startsWith('ق')),
        ),
        isTrue,
        reason: 'One-letter suggestions must start a food word: ${food.nameFa}',
      );
    }
    expect(index.search('قو').first.id, 'ghormeh-sabzi');
    expect(index.search('قورمه سبزی').first.id, 'ghormeh-sabzi');
    expect(index.search('  '), isEmpty);
    expect(index.search('ق', limit: 0), isEmpty);
    expect(index.search('ق', limit: 2), hasLength(2));
  });

  test('Persian and Arabic letters, accents and joiners match equally', () {
    expect(
      index.search('كباب').map((food) => food.id),
      index.search('کباب').map((food) => food.id),
    );
    expect(index.search('شيرازي').first.id, 'salad-shirazi');
    expect(index.search('قُورمه‌سَبزی').first.id, 'ghormeh-sabzi');
    expect(index.search('قورمهسبزی').first.id, 'ghormeh-sabzi');
  });

  test('smart phrases suggest the current food after quantities and units', () {
    for (final input in [
      'دو قاشق بر',
      '۲ قاشق بر',
      'یه بشقاب کوچک بر',
      'قورمه سبزی با ۱۰ قاشق بر',
    ]) {
      expect(smartFoodSuggestionQuery(input, servingUnits), 'بر');
    }
    expect(smartFoodSuggestionQuery('یه قو', servingUnits), 'قو');
    expect(smartFoodSuggestionQuery('۲ قاشق', servingUnits), isEmpty);
    expect(smartFoodSuggestionQuery('', servingUnits), isEmpty);
    expect(
      smartFoodTextBeforeCurrentSuggestion('قورمه سبزی با ۱۰ قاشق بر'),
      'قورمه سبزی',
    );
    expect(
      smartFoodTextBeforeCurrentSuggestion('  ۲ قاشق قورمه‌سبزی و برنج با مرغ'),
      '۲ قاشق قورمه‌سبزی و برنج',
    );
    expect(smartFoodTextBeforeCurrentSuggestion('۱۰ قاشق برنج'), isEmpty);
  });

  test('custom foods and exact aliases appear once before longer matches', () {
    const homemade = Food(
      id: 'my-salad',
      nameFa: 'سالاد خانگی من',
      aliases: ['سالاد خیار', 'سالاد خیار'],
      group: FoodGroup.vegetable,
      per100: Nutrients(kcal: 40, protein: 2, fat: 1, carbs: 5),
    );
    final customIndex = FoodSuggestionIndex([...bundledFoods, homemade]);
    final hits = customIndex.search('سالاد خیار');
    expect(hits.first.id, homemade.id);
    expect(hits.where((food) => food.id == homemade.id), hasLength(1));
    expect(customIndex.search('هیچغذاییباایننامنیست'), isEmpty);
  });
}
