import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/ui/theme.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/state/app_state.dart';
import 'package:roozehyar/ui/screens/add_meal_screen.dart';
import 'package:roozehyar/ui/widgets/common.dart';

Widget _host(
  AppState state, {
  double scale = 1,
  double keyboardInset = 0,
  bool dark = false,
}) => MaterialApp(
  theme: dark ? AppTheme.dark() : AppTheme.light(),
  home: AppScope(state: state, child: const AddMealScreen()),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      textScaler: TextScaler.linear(scale),
      viewInsets: EdgeInsets.only(bottom: keyboardInset),
      disableAnimations: true,
    ),
    child: Directionality(textDirection: TextDirection.rtl, child: child!),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temporary;
  late AppState state;

  setUp(() async {
    temporary = Directory.systemTemp.createTempSync('rz_entry_polish');
    Store.dirOverride = temporary;
    state = await AppState.boot();
  });

  tearDown(() {
    state.dispose();
    Store.dirOverride = null;
    temporary.deleteSync(recursive: true);
  });

  Future<void> narrow(WidgetTester tester, {double width = 360}) async {
    await tester.binding.setSurfaceSize(Size(width, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
  }

  testWidgets('typing suggests foods directly above an open keyboard', (
    tester,
  ) async {
    await narrow(tester);
    await tester.pumpWidget(_host(state));
    await tester.pumpAndSettle();
    final input = find.byKey(const ValueKey('smart-food-input'));
    await tester.enterText(input, 'قو');
    await tester.pumpWidget(_host(state, keyboardInset: 300));
    await tester.pumpAndSettle();

    final suggestion = find.byKey(
      const ValueKey('food-suggestion-ghormeh-sabzi'),
    );
    expect(suggestion, findsOneWidget);
    final bounds = tester.getRect(suggestion);
    expect(bounds.top, greaterThanOrEqualTo(0));
    expect(bounds.bottom, lessThanOrEqualTo(500));
    expect(find.text('پیشنهاد برای «قو»'), findsOneWidget);
    expect(
      tester.widget<TextField>(input).textInputAction,
      TextInputAction.search,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'suggestion selection preserves typed quantity and creates draft',
    (tester) async {
      await narrow(tester);
      await tester.pumpWidget(_host(state));
      await tester.pumpAndSettle();
      final input = find.byKey(const ValueKey('smart-food-input'));
      await tester.enterText(input, '۱۰ قاشق قورمه');
      await tester.pumpAndSettle();
      final suggestion = find.byKey(
        const ValueKey('food-suggestion-ghormeh-sabzi'),
      );
      await tester.ensureVisible(suggestion);
      await tester.pumpAndSettle();
      await tester.tap(suggestion);
      await tester.pumpAndSettle();
      expect(find.text('۱۲۰ گرم'), findsOneWidget);
      await tester.ensureVisible(find.text('افزودن'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('افزودن'));
      await tester.pumpAndSettle();

      expect(tester.widget<TextField>(input).controller!.text, isEmpty);
      expect(find.text('ثبت وعده'), findsOneWidget);
      final draft = find.byWidgetPredicate(
        (widget) =>
            widget is SoftCard &&
            widget.key is ValueKey<String> &&
            (widget.key! as ValueKey<String>).value.startsWith('draft-food-'),
      );
      await tester.scrollUntilVisible(
        draft,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('مواد اولیه و دستور تهیه'), findsOneWidget);
      expect(
        state.data.meals,
        isEmpty,
      ); // Confirming a suggestion only drafts it.
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'choosing the final food preserves the earlier unhandled phrase',
    (tester) async {
      await narrow(tester);
      await tester.pumpWidget(_host(state));
      await tester.pumpAndSettle();
      final input = find.byKey(const ValueKey('smart-food-input'));
      await tester.enterText(input, 'قورمه سبزی با ۱۰ قاشق برنج سف');
      await tester.pumpAndSettle();
      final suggestion = find.byKey(const ValueKey('food-suggestion-chelo'));
      await tester.ensureVisible(suggestion);
      await tester.pumpAndSettle();
      await tester.tap(suggestion);
      await tester.pumpAndSettle();
      expect(find.text('۱۲۰ گرم'), findsOneWidget);
      await tester.ensureVisible(find.text('افزودن'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('افزودن'));
      await tester.pumpAndSettle();

      final drafts = find.byWidgetPredicate(
        (widget) =>
            widget is SoftCard &&
            widget.key is ValueKey<String> &&
            (widget.key! as ValueKey<String>).value.startsWith('draft-food-'),
      );
      await tester.scrollUntilVisible(
        drafts,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(drafts, findsOneWidget); // Only the selected rice was added.
      expect(find.text('ادامه ثبت'), findsOneWidget);
      await tester.tap(find.text('ادامه ثبت'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(input).controller!.text, 'قورمه سبزی');
      expect(
        find.byKey(const ValueKey('food-suggestion-ghormeh-sabzi')),
        findsOneWidget,
      );
      expect(state.data.meals, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('clear resets suggestions and large RTL actions remain usable', (
    tester,
  ) async {
    await narrow(tester, width: 320);
    await tester.pumpWidget(_host(state, dark: true, scale: 2));
    await tester.pumpAndSettle();
    for (final key in ['add-meal-photo-action', 'add-meal-barcode-action']) {
      final action = find.byKey(ValueKey(key));
      expect(tester.getSize(action).width, 288);
      expect(tester.getSize(action).height, greaterThanOrEqualTo(80));
    }
    await tester.tap(find.byKey(const ValueKey('add-meal-barcode-action')));
    await tester.pumpAndSettle();
    expect(find.text('ورود دستی کد'), findsOneWidget);
    await tester.ensureVisible(find.text('ورود دستی کد'));
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.text('ورود دستی کد')).bottom,
      lessThanOrEqualTo(800),
    );
    Navigator.of(tester.element(find.byType(BottomSheet))).pop();
    await tester.pumpAndSettle();

    final input = find.byKey(const ValueKey('smart-food-input'));
    await tester.ensureVisible(input);
    await tester.enterText(input, 'شيرازي');
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('food-suggestion-salad-shirazi')),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('پاک کردن متن'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('food-suggestion-salad-shirazi')),
      findsNothing,
    );
    expect(tester.widget<TextField>(input).controller!.text, isEmpty);
    expect(tester.takeException(), isNull);
  });
}
