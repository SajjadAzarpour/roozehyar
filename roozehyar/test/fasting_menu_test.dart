import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/ui/theme.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/domain/fasting/fasting.dart';
import 'package:roozehyar/state/app_state.dart';
import 'package:roozehyar/ui/screens/fast_checkin_screen.dart';
import 'package:roozehyar/ui/screens/fasting_screen.dart';
import 'package:roozehyar/ui/widgets/common.dart';

Widget _wrap(AppState state, {double textScale = 1}) => MaterialApp(
  theme: AppTheme.light(),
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
    tmp = Directory.systemTemp.createTempSync('rz_fasting_menu');
    Store.dirOverride = tmp;
    state = await AppState.boot();
  });
  tearDown(() async {
    await Store().eraseAll();
    state.dispose();
    Store.dirOverride = null;
    await tmp.delete(recursive: true);
  });

  void seedRunningSession() {
    state.data = state.data.copyWith(
      sessions: FastingSession(
        id: 'menu-test-session',
        scheduleId: '16x8',
        targetHours: 16,
        startedAtUtc: state.now.toUtc().subtract(const Duration(hours: 2)),
      ),
    );
  }

  testWidgets('fasting actions stay inside a narrow screen with large text', (
    tester,
  ) async {
    seedRunningSession();
    await tester.binding.setSurfaceSize(const Size(320, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_wrap(state, textScale: 2));
    await tester.pumpAndSettle();

    final pause = find.ancestor(
      of: find.text('توقف موقت'),
      matching: find.byWidgetPredicate((widget) => widget is OutlinedButton),
    );
    final end = find.ancestor(
      of: find.text('پایان فست'),
      matching: find.byWidgetPredicate((widget) => widget is FilledButton),
    );
    await tester.ensureVisible(end);
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(end).dy,
      greaterThan(tester.getBottomLeft(pause).dy),
    );
    for (final button in [pause, end]) {
      final bounds = tester.getRect(button);
      expect(bounds.left, greaterThanOrEqualTo(0));
      expect(bounds.right, lessThanOrEqualTo(320));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('schedule menu scrolls in landscape and shows the current plan', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(640, 360));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_wrap(state, textScale: 2));
    await tester.pumpAndSettle();
    final changePlan = find.text('تغییر برنامه فست');
    await tester.ensureVisible(changePlan);
    await tester.pumpAndSettle();
    // Start the async selection flow on the real clock so disk persistence
    // can finish before the temporary directory is removed.
    await tester.runAsync(() => tester.tap(changePlan));
    await tester.pumpAndSettle();

    final currentTile = find.widgetWithText(
      ListTile,
      state.currentSchedule().labelFa,
    );
    expect(tester.widget<ListTile>(currentTile).selected, isTrue);
    final lastPlan = find.text(FastingSchedule.presets.last.labelFa);
    await tester.ensureVisible(lastPlan);
    await tester.pumpAndSettle();
    expect(tester.getRect(lastPlan).bottom, lessThanOrEqualTo(360));
    expect(tester.takeException(), isNull);

    final nextPlan = find.text('۱۴:۱۰');
    await tester.ensureVisible(nextPlan);
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      final saved = Completer<void>();
      void didSave() {
        if (state.currentSchedule().id == '14x10' && !saved.isCompleted) {
          saved.complete();
        }
      }

      state.addListener(didSave);
      try {
        await tester.tap(nextPlan);
        await saved.future;
      } finally {
        state.removeListener(didSave);
      }
      final persisted = await Store().load();
      expect(persisted.profile.scheduleId, '14x10');
    });
    await tester.pumpAndSettle();
    expect(state.currentSchedule().id, '14x10');
    expect(find.byType(BottomSheet), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dismissing an early-exit reason keeps the current fast open', (
    tester,
  ) async {
    seedRunningSession();
    await tester.binding.setSurfaceSize(const Size(320, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_wrap(state));
    await tester.pumpAndSettle();
    final end = find.text('پایان فست');
    await tester.ensureVisible(end);
    await tester.pumpAndSettle();
    await tester.tap(end);
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);

    Navigator.of(tester.element(find.byType(BottomSheet))).pop();
    await tester.pumpAndSettle();

    expect(find.byType(BottomSheet), findsNothing);
    expect(find.byType(FastCheckinScreen), findsNothing);
    expect(state.activeSession?.status, SessionStatus.running);
    expect(tester.takeException(), isNull);
  });
}
