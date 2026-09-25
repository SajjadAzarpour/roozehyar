// Dev tool (not part of the suite): prints the golden pin table for
// test/food_golden_test.dart. Regenerate after an *intentional* dataset
// change with:
//   flutter test tool/dump_food_pins_test.dart
// then paste the printed map literal into the golden test.
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/data/store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('dump golden pins', () async {
    final foods = await Store.loadFoods();
    // ignore: avoid_print
    print('BEGIN_PINS');
    // ignore: avoid_print
    print(
      foods
          .map(
            (f) =>
                "  '${f.id}': (${f.per100.kcal}, ${f.per100.protein}, "
                '${f.per100.fat}, ${f.per100.carbs}),',
          )
          .join('\n'),
    );
    // ignore: avoid_print
    print('END_PINS ${foods.length}');
  });
}
