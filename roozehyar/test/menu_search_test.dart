import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/ui/theme.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/state/app_state.dart';
import 'package:roozehyar/ui/screens/learning_screen.dart';
import 'package:roozehyar/ui/screens/more_screen.dart';
import 'package:roozehyar/ui/screens/plan_screen.dart';
import 'package:roozehyar/ui/widgets/common.dart';

const _search = ValueKey('menu-search');
const _clear = ValueKey('menu-search-clear');
const _empty = ValueKey('menu-search-empty');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temporaryDirectory;
  late AppState state;

  setUp(() async {
    temporaryDirectory = Directory.systemTemp.createTempSync('rz_menu_search');
    Store.dirOverride = temporaryDirectory;
    state = await AppState.boot();
    state.data = state.data.copyWith(onboarded: true);
  });

  tearDown(() {
    state.dispose();
    Store.dirOverride = null;
    temporaryDirectory.deleteSync(recursive: true);
  });

  Future<void> mount(WidgetTester tester, {bool dark = false}) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: dark ? AppTheme.dark() : AppTheme.light(),
        builder: (context, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: AppScope(state: state, child: const MoreScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'menu search normalizes Arabic letters and opens matching route',
    (tester) async {
      await mount(tester);
      await tester.enterText(find.byKey(_search), 'يادگيري');
      await tester.pumpAndSettle();
      expect(find.text('یادگیری'), findsOneWidget);
      expect(find.text('حالت رمضان'), findsNothing);
      expect(find.text('برنامه هفته و لیست خرید'), findsNothing);
      // Both Arabic ك and ي should match Persian کیتو in the learning subtitle.
      await tester.enterText(find.byKey(_search), 'كيتو');
      await tester.pumpAndSettle();
      expect(find.text('یادگیری'), findsOneWidget);
      expect(find.byKey(_empty), findsNothing);
      await tester.tap(find.text('یادگیری'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(LearningScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'quick search includes featured tools and opens weekly planning',
    (tester) async {
      await mount(tester);
      await tester.tap(find.widgetWithText(ActionChip, 'خرید'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byKey(_search)).controller!.text,
        'خرید',
      );
      expect(find.text('برنامه هفته و لیست خرید'), findsOneWidget);
      expect(find.text('ماموریت‌ها و جوایز'), findsNothing);
      await tester.tap(find.text('برنامه هفته و لیست خرید'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(PlanScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final dark in [false, true]) {
    testWidgets('no-match reset and clear restore all tools, dark=$dark', (
      tester,
    ) async {
      await mount(tester, dark: dark);
      await tester.enterText(find.byKey(_search), 'هیچ‌ابزاراینجانیست');
      await tester.pumpAndSettle();
      expect(find.byKey(_empty), findsOneWidget);
      expect(find.text('ابزاری با این نام پیدا نشد'), findsOneWidget);
      await tester.tap(find.text('نمایش همه ابزارها'));
      await tester.pumpAndSettle();
      expect(find.byKey(_empty), findsNothing);
      expect(
        tester.widget<TextField>(find.byKey(_search)).controller!.text,
        isEmpty,
      );
      expect(find.text('برنامه هفته و لیست خرید'), findsOneWidget);
      expect(find.byKey(_clear), findsNothing);
      await tester.enterText(find.byKey(_search), '  كيتو  ');
      await tester.pumpAndSettle();
      expect(find.text('یادگیری'), findsOneWidget);
      await tester.tap(find.byKey(_clear));
      await tester.pumpAndSettle();
      expect(find.text('ماموریت‌ها و جوایز'), findsOneWidget);
      expect(find.byKey(_clear), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
