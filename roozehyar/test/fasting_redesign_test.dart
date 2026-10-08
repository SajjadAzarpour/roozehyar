import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/format.dart';
import 'package:roozehyar/core/jalali/jalali.dart';
import 'package:roozehyar/core/ui/theme.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/domain/fasting/fasting.dart';
import 'package:roozehyar/state/app_state.dart';
import 'package:roozehyar/ui/screens/fasting_screen.dart';
import 'package:roozehyar/ui/widgets/common.dart';

Widget _wrap(AppState state, {bool dark = false, double textScale = 1}) =>
    MaterialApp(
      theme: dark ? AppTheme.dark() : AppTheme.light(),
      home: AppScope(state: state, child: const FastingScreen()),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
          disableAnimations: true,
        ),
        child: Directionality(textDirection: TextDirection.rtl, child: child!),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late AppState state;

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('rz_fasting_redesign');
    Store.dirOverride = tmp;
    state = await AppState.boot();
    state.now = DateTime(2026, 10, 6, 21, 30);
  });

  tearDown(() async {
    await Store().eraseAll();
    state.dispose();
    Store.dirOverride = null;
    await tmp.delete(recursive: true);
  });

  testWidgets('start preview explains tomorrow without overflowing large RTL', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_wrap(state, textScale: 2));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('fasting-garden-artwork')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('fasting-accessible-reading')),
      findsOneWidget,
    );
    expect(find.text('با ریتم خودت'), findsOneWidget);
    expect(find.text('فردا · پایان پیشنهادی'), findsOneWidget);
    expect(find.text('۰۹:۳۰'), findsOneWidget);
    await tester.ensureVisible(find.text('شروع فست پیشنهادی'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('paused timer excludes pause and withholds a fixed finish time', (
    tester,
  ) async {
    state.data = state.data.copyWith(
      sessions: FastingSession(
        id: 'paused-redesign',
        scheduleId: '16x8',
        targetHours: 16,
        startedAtUtc: state.now.toUtc().subtract(const Duration(hours: 2)),
        status: SessionStatus.paused,
        pausedAtUtc: state.now.toUtc().subtract(const Duration(minutes: 30)),
      ),
    );
    await tester.binding.setSurfaceSize(const Size(320, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_wrap(state, dark: true, textScale: 2));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('fasting-garden-artwork')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('fasting-accessible-reading')),
      findsOneWidget,
    );
    expect(find.text(Fmt.clock(const Duration(minutes: 90))), findsOneWidget);
    expect(
      tester
          .widget<LinearProgressIndicator>(
            find.byKey(const ValueKey('fasting-live-progress')),
          )
          .value,
      closeTo(90 / (16 * 60), 0.0001),
    );
    expect(
      find.text('زمان‌سنج متوقف است؛ زمان توقف در فست حساب نمی‌شود.'),
      findsOneWidget,
    );
    expect(find.text('پس از ادامه'), findsOneWidget);
    await tester.ensureVisible(find.text('ادامه'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('garden opening presents one live timer with real progress', (
    tester,
  ) async {
    state.data = state.data.copyWith(
      sessions: FastingSession(
        id: 'garden-running',
        scheduleId: '16x8',
        targetHours: 16,
        startedAtUtc: state.now.toUtc().subtract(const Duration(hours: 3)),
        status: SessionStatus.running,
      ),
    );
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_wrap(state));
    await tester.pumpAndSettle();

    expect(
      tester
          .getSize(find.byKey(const ValueKey('fasting-garden-artwork')))
          .height,
      greaterThan(260),
    );
    expect(
      find.byKey(const ValueKey('fasting-accessible-reading')),
      findsNothing,
    );
    expect(find.text(Fmt.clock(const Duration(hours: 3))), findsOneWidget);
    expect(find.text('زمان سپری‌شده'), findsOneWidget);
    expect(
      tester
          .widget<LinearProgressIndicator>(
            find.byKey(const ValueKey('fasting-live-progress')),
          )
          .value,
      closeTo(3 / 16, 0.0001),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('recent history includes early endings and shows newest 3', (
    tester,
  ) async {
    final today = JalaliDate.fromDateTime(state.now);
    state.data = state.data.copyWith(
      history: [
        for (var i = 0; i < 4; i++)
          FastHistory(
            sessionId: 'history-$i',
            dateKey: today.addDays(i - 3).key,
            targetHours: 12,
            actualHours: i == 3 ? 4 : 12,
            completed: i != 3,
          ),
      ],
    );
    await tester.binding.setSurfaceSize(const Size(320, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_wrap(state, dark: true, textScale: 2));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('آخرین ثبت‌ها'),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text(today.shortFa), findsOneWidget);
    expect(find.text(today.addDays(-3).shortFa), findsNothing);
    expect(find.text('زودتر پایان یافت'), findsOneWidget);
    expect(find.text('کامل شد'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}
