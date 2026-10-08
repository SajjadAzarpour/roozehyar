import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/ui/theme.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/domain/nutrition/nutrition_engine.dart';
import 'package:roozehyar/domain/safety/safety.dart';
import 'package:roozehyar/state/app_state.dart';
import 'package:roozehyar/ui/screens/profile_screen.dart';
import 'package:roozehyar/ui/widgets/common.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late AppState state;

  setUp(() async {
    directory = Directory.systemTemp.createTempSync('fastino_profile_recheck_');
    Store.dirOverride = directory;
    state = await AppState.boot();
  });
  tearDown(() async {
    await state.subscription.flush();
    state.dispose();
    Store.dirOverride = null;
    await directory.delete(recursive: true);
  });

  Future<void> mount(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: AppScope(state: state, child: const ProfileScreen()),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(2),
            viewInsets: const EdgeInsets.only(bottom: 280),
            disableAnimations: true,
          ),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: child!,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> reveal(WidgetTester tester, String key) async {
    await tester.scrollUntilVisible(
      find.byKey(ValueKey(key)),
      350,
      scrollable: find
          .descendant(
            of: find.byKey(const ValueKey('profile-scroll')),
            matching: find.byType(Scrollable),
          )
          .first,
      maxScrolls: 50,
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'custom Jalali date errors fit small phone with keyboard and large text',
    (tester) async {
      await mount(tester);
      await reveal(tester, 'profile-range-custom');
      await tester.tap(find.byKey(const ValueKey('profile-range-custom')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.enterText(find.byType(TextFormField).first, 'not-a-date');
      await tester.enterText(find.byType(TextFormField).last, 'not-a-date');
      await tester.tap(find.text('نمایش'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('تاریخ شمسی معتبر تا امروز وارد کن.'), findsNWidgets(2));
      await tester.tap(find.text('انصراف'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'combined body form saves the final weight and height on a narrow phone',
    (tester) async {
      state.data = state.data.copyWith(
        profile: state.data.profile.copyWith(
          body: const BodyProfile(
            age: 30,
            sex: Sex.male,
            heightCm: 175,
            weightKg: 80,
            activity: ActivityLevel.light,
          ),
          mode: AppMode.keto,
          screening: const ScreeningAnswers(flags: {}),
        ),
      );
      await mount(tester);
      await reveal(tester, 'profile-edit-body');
      await tester.tap(find.byKey(const ValueKey('profile-edit-body')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final fields = find.byType(TextFormField);
      await tester.ensureVisible(fields.at(1));
      await tester.enterText(fields.at(1), '۲۲۰');
      await tester.ensureVisible(fields.at(2));
      await tester.enterText(fields.at(2), '۱۰۰');
      await tester.ensureVisible(find.text('ذخیره مشخصات'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ذخیره مشخصات'));
      await tester.pump();
      expect(tester.widget<TextFormField>(fields.first).enabled, isFalse);
      for (
        var attempt = 0;
        attempt < 40 && fields.evaluate().isNotEmpty;
        attempt++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
      await tester.pumpAndSettle();
      expect(fields, findsNothing);
      expect(state.data.profile.body.heightCm, 220);
      expect(state.data.profile.body.weightKg, 100);
      expect(state.data.profile.screening.hasRisk, isFalse);
      expect(state.data.profile.mode, AppMode.keto);
      expect(state.data.weights.single.kg, 100);
      final stored = (await tester.runAsync(() => Store().load()))!;
      expect(stored.profile.body.heightCm, 220);
      expect(stored.profile.body.weightKg, 100);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'name validation fits a narrow keyboard viewport with large text',
    (tester) async {
      await mount(tester);
      await reveal(tester, 'profile-edit-name');
      await tester.tap(find.byKey(const ValueKey('profile-edit-name')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.enterText(find.byType(TextFormField), '');
      await tester.tap(find.text('ذخیره'));
      await tester.pumpAndSettle();
      expect(find.text('یک نام انتخاب کن.'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('انصراف'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}
