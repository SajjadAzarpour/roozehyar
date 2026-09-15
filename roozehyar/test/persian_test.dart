// Persian-language tests (spec §12): ی/ي، ک/ك، digits، نیم‌فاصله، colloquial.
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/persian/fa.dart';
import 'package:roozehyar/core/jalali/jalali.dart';
import 'package:roozehyar/data/food_db.dart';
import 'package:roozehyar/domain/parser/food_parser.dart';

void main() {
  group('normalize', () {
    test('ی/ي equivalent', () {
      expect(Fa.normalize('بشقاب'), Fa.normalize('بشقاب'));
      // Arabic ي inside a word maps to Persian ی; compare against explicit ی form.
      expect(Fa.normalize('قوريمه'), Fa.normalize('قوریمه'));
      expect(Fa.normalize('کباب'), Fa.normalize('كباب'));
    });

    test('digits normalize to latin', () {
      expect(Fa.normalize('۱۲ قاشق'), '12 قاشق');
      expect(Fa.normalize('12 قاشق'), '12 قاشق');
      expect(Fa.normalize('١٢ قاشق'), '12 قاشق');
    });

    test('نیم‌فاصله and spaces collapse', () {
      expect(Fa.normalize('قورمه‌سبزی'), 'قورمهسبزی');
      expect(Fa.normalize('قورمه سبزی'), 'قورمه سبزی');
      expect(Fa.normalize('  قورمه   سبزی '), 'قورمه سبزی');
    });

    test('ZWNJ removal makes words comparable', () {
      expect(Fa.normalize('نان\u200Cسنگک'), 'نانسنگک');
    });
  });

  group('fuzzy search', () {
    test('common typo still finds قورمه‌سبزی', () {
      final hits = searchFoods(Fa.normalize('قورمه سبزی'), bundledFoods);
      expect(hits.first.id, 'ghormeh-sabzi');
    });
    test('colloquial alias قرمه سبزی finds the stew', () {
      final hits = searchFoods(Fa.normalize('قرمه'), bundledFoods);
      expect(hits.map((e) => e.id), contains('ghormeh-sabzi'));
    });
    test('regional alias فسنجون', () {
      final hits = searchFoods(Fa.normalize('فسنجون'), bundledFoods);
      expect(hits.map((e) => e.id), contains('fesenan'));
    });
    test('nan sangak via سنگک', () {
      final hits = searchFoods(Fa.normalize('سنگک'), bundledFoods);
      expect(hits.map((e) => e.id), contains('nan-sangak'));
    });
  });

  group('smart text entry (acceptance criterion #3)', () {
    test('یه بشقاب قورمه سبزی با ۱۰ قاشق برنج', () {
      final parsed = parseFoodText(
          'یه بشقاب قورمه سبزی با ۱۰ قاشق برنج', bundledFoods, servingUnits);
      expect(parsed.matches.length, greaterThanOrEqualTo(2));
      final names = parsed.matches.map((m) => m.food.nameFa).toList();
      expect(names.any((n) => n.contains('قورمه‌سبزی')), isTrue);
      expect(names.any((n) => n.contains('برنج') || n.contains('چلو')), isTrue);
      final rice =
          parsed.matches.firstWhere((m) => m.food.nameFa.contains('برنج') ||
              m.food.nameFa.contains('چلو'));
      // 10 قاشق ~ 120g
      expect(rice.grams, greaterThan(80));
      expect(rice.grams, lessThan(200));
    });

    test('دو کفگیر عدس پلو با کمی گوشت', () {
      final parsed = parseFoodText('دو کفگیر عدس پلو با کمی گوشت',
          bundledFoods, servingUnits);
      expect(parsed.matches, isNotEmpty);
      final first = parsed.matches.first;
      expect(first.food.nameFa, contains('عدس‌پلو'));
      expect(first.count, 2);
      expect(first.grams, closeTo(120, 1));
    });

    test('یک کف دست سنگک و پنیر', () {
      final parsed = parseFoodText('یک کف دست سنگک و پنیر',
          bundledFoods, servingUnits);
      final names = parsed.matches.map((m) => m.food.nameFa).toList();
      expect(names.any((n) => n.contains('سنگک')), isTrue);
      expect(names.any((n) => n.contains('پنیر')), isTrue);
    });

    test('سه عدد گردو و یک استکان چای بدون قند', () {
      final parsed = parseFoodText('سه عدد گردو و یک استکان چای بدون قند',
          bundledFoods, servingUnits);
      final names = parsed.matches.map((m) => m.food.nameFa).toList();
      expect(names.any((n) => n.contains('گردو')), isTrue);
      expect(names.any((n) => n.contains('چای')), isTrue);
    });

    test('mixed entry with several foods yields several matches', () {
      final parsed = parseFoodText('برنج با خورش قیمه و ماست و خیاری',
          bundledFoods, servingUnits);
      expect(parsed.matches.length, greaterThanOrEqualTo(3));
    });

    test('colloquial quantities: یه و دوتا و نصف', () {
      final a = parseFoodText('یه کفگیر برنج', bundledFoods, servingUnits);
      expect(a.matches.single.count, closeTo(1, 0.01));
      final b = parseFoodText('دوتا سیب', bundledFoods, servingUnits);
      expect(b.matches.single.count, closeTo(2, 0.01));
      final c = parseFoodText('نصف کاسه آش رشته', bundledFoods, servingUnits);
      expect(c.matches.single.count, closeTo(0.5, 0.01));
    });

    test('clarifying question when portion ambiguous for mixed dish', () {
      final parsed = parseFoodText('قورمه سبزی', bundledFoods, servingUnits);
      expect(parsed.matches.single.needsClarification, isTrue);
      expect(parsed.matches.single.clarificationFa, isNotNull);
    });

    test('unknown word reported unmatched', () {
      final parsed = parseFoodText('ززپلوک فیجیووق', bundledFoods, servingUnits);
      expect(parsed.matches, isEmpty);
      expect(parsed.unmatchedWords, isNotEmpty);
    });
  });

  group('Jalali calendar', () {
    test('known anchors match official Iranian calendar', () {
      expect(JalaliDate.fromDateTime(DateTime(2026, 9, 15)),
          const JalaliDate(1405, 6, 24));
      expect(JalaliDate.fromDateTime(DateTime(2026, 3, 21)),
          const JalaliDate(1405, 1, 1));
      expect(JalaliDate.fromDateTime(DateTime(2025, 3, 21)),
          const JalaliDate(1404, 1, 1));
      expect(JalaliDate.fromDateTime(DateTime(1979, 2, 11)),
          const JalaliDate(1357, 11, 22));
    });
    test('round-trip conversions', () {
      for (final d in [
        DateTime(2024, 1, 1),
        DateTime(2024, 12, 31),
        DateTime(2026, 6, 16),
        DateTime(2000, 2, 29),
      ]) {
        final j = JalaliDate.fromDateTime(d);
        final back = JalaliDate.toGregorianDate(j);
        expect(back, DateTime(d.year, d.month, d.day));
      }
    });
    test('leap years', () {
      expect(JalaliDate.isLeapYear(1403), isTrue);
      expect(JalaliDate.isLeapYear(1405), isFalse);
      expect(JalaliDate.daysInMonth(1403, 12), 30);
      expect(JalaliDate.daysInMonth(1405, 12), 29);
    });
    test('addDays crossing month/year', () {
      expect(const JalaliDate(1405, 12, 29).addDays(1),
          const JalaliDate(1406, 1, 1));
      expect(const JalaliDate(1405, 6, 31).addDays(1),
          const JalaliDate(1405, 7, 1));
      expect(const JalaliDate(1405, 1, 1).addDays(-1),
          const JalaliDate(1404, 12, 29));
    });
    test('Jalali date key boundaries and weekday', () {
      const d = JalaliDate(1405, 6, 24);
      expect(d.key, '1405-06-24');
      expect(JalaliDate.fromKey('1405-06-24'), d);
      expect(JalaliDate.weekDays[d.weekday], 'سه‌شنبه'); // 2026-09-15 is a Tuesday
    });
  });

  group('persian digit helper', () {
    test('toPersianDigits handles latin and arabic digits', () {
      expect(Fa.toPersianDigits('12'), '۱۲');
      expect(Fa.toPersianDigits('٣٤'), '۳۴');
      expect(Fa.toPersianDigits('۵۶'), '۵۶');
    });
  });
}
