import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/ui/theme.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/domain/gamification/growth_journey.dart';
import 'package:roozehyar/state/app_state.dart';
import 'package:roozehyar/ui/screens/growth_journey_screen.dart';
import 'package:roozehyar/ui/widgets/common.dart';
import 'package:roozehyar/ui/widgets/growth_artwork.dart';

Widget _wrap(AppState state, {double textScale = 1, bool dark = false}) =>
    MaterialApp(
      theme: dark ? AppTheme.dark() : AppTheme.light(),
      home: AppScope(state: state, child: const GrowthJourneyScreen()),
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
  late Directory directory;
  late AppState state;

  setUp(() async {
    directory = Directory.systemTemp.createTempSync('fastino_growth_widget');
    Store.dirOverride = directory;
    state = await AppState.boot();
  });

  tearDown(() async {
    state.dispose();
    Store.dirOverride = null;
    await Future<void>.delayed(const Duration(milliseconds: 30));
    await directory.delete(recursive: true);
  });

  testWidgets('locked node previews XP requirement without granting reward', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_wrap(state));
    await tester.pumpAndSettle();
    final node = find.byKey(const ValueKey('growth-level-2'));
    await tester.ensureVisible(node);
    await tester.pumpAndSettle();
    await tester.tap(node);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('growth-unlock-requirement')),
      findsOneWidget,
    );
    final action = tester.widget<GardenActionButton>(
      find.byKey(const ValueKey('growth-equip-reward')),
    );
    expect(action.onPressed, isNull);
    expect(state.growth.isRewardUnlocked('level_002'), isFalse);
    expect(state.xp, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('unlocked avatar selection is persisted through reward sheet', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(412, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    state.data = state.data.copyWith(xp: GrowthJourney.xpThreshold(10));
    await tester.pumpWidget(_wrap(state));
    await tester.pumpAndSettle();
    final node = find.byKey(const ValueKey('growth-level-10'));
    await tester.ensureVisible(node);
    await tester.pumpAndSettle();
    await tester.tap(node);
    await tester.pumpAndSettle();
    final action = find.byKey(const ValueKey('growth-equip-reward'));
    await tester.ensureVisible(action);
    await tester.runAsync(() async {
      await tester.tap(action);
      await Future<void>.delayed(const Duration(milliseconds: 120));
    });
    await tester.pumpAndSettle();
    expect(state.growth.activeAvatarId, 'spring_bird');
    final reloaded = await tester.runAsync(() => Store().load());
    expect(reloaded!.growth.activeAvatarId, 'spring_bird');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'future chapter has exactly ten distinct gated levels through 110',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(_wrap(state, textScale: 2, dark: true));
      await tester.pumpAndSettle();
      final selector = find.byKey(const ValueKey('growth-chapter-selector'));
      await tester.ensureVisible(selector);
      await tester.pumpAndSettle();
      await tester.tap(selector);
      await tester.pumpAndSettle();
      final chapter = find.byKey(const ValueKey('growth-chapter-11'));
      await tester.ensureVisible(chapter);
      await tester.pumpAndSettle();
      await tester.tap(chapter);
      await tester.pumpAndSettle();
      await tester.drag(
        find.byKey(const ValueKey('sky-garden-scroll')),
        const Offset(0, -550),
      );
      await tester.pumpAndSettle();
      for (var level = 101; level <= 110; level++) {
        expect(find.byKey(ValueKey('growth-level-$level')), findsOneWidget);
      }
      expect(find.byKey(const ValueKey('growth-level-111')), findsNothing);
      final last = find.byKey(const ValueKey('growth-level-110'));
      await tester.ensureVisible(last);
      await tester.pumpAndSettle();
      await tester.tap(last);
      await tester.pumpAndSettle();
      expect(find.text('این جایزه هنوز قفل است'), findsOneWidget);
      expect(state.growth.highestLevel, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('frame equip is visible and never changes earned XP', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final xp = GrowthJourney.xpThreshold(8);
    state.data = state.data.copyWith(xp: xp);
    await tester.pumpWidget(_wrap(state));
    await tester.pumpAndSettle();
    final node = find.byKey(const ValueKey('growth-level-3'));
    await tester.ensureVisible(node);
    await tester.pumpAndSettle();
    await tester.tap(node);
    await tester.pumpAndSettle();
    final equip = find.byKey(const ValueKey('growth-equip-reward'));
    await tester.ensureVisible(equip);
    await tester.runAsync(() async {
      await tester.tap(equip);
      await Future<void>.delayed(const Duration(milliseconds: 120));
    });
    await tester.pumpAndSettle();
    expect(state.growth.equippedFrame?.id, 'level_003');
    expect(state.xp, xp);
    await tester.drag(
      find.byKey(const ValueKey('sky-garden-scroll')),
      const Offset(0, 1000),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widgetList<GameAvatar>(find.byType(GameAvatar))
          .any((avatar) => avatar.frameId == 'level_003'),
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'retained earned level uses retained progress after XP decreases',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final earned = state.growth.reconcileXp(GrowthJourney.xpThreshold(23));
      state.data = state.data.copyWith(growth: earned, xp: 0);
      await tester.pumpWidget(_wrap(state));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('growth-map-3')), findsOneWidget);
      expect(
        tester
            .widget<LinearProgressIndicator>(
              find.byType(LinearProgressIndicator),
            )
            .value,
        state.journeyProgress.fraction,
      );
      expect(state.growth.highestLevel, 23);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('equipped title, badge, chest and sticker fit a narrow phone', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var growth = state.growth.reconcileXp(GrowthJourney.xpThreshold(8));
    for (final id in ['level_001', 'level_002', 'level_005', 'level_008']) {
      growth = growth.equipReward(id);
    }
    state.data = state.data.copyWith(
      growth: growth,
      xp: GrowthJourney.xpThreshold(8),
    );
    await tester.pumpWidget(_wrap(state, textScale: 2, dark: true));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(const ValueKey('sky-garden-scroll')),
      const Offset(0, -700),
    );
    await tester.pumpAndSettle();
    for (final kind in ['title', 'badge', 'chest', 'sticker']) {
      expect(find.byKey(ValueKey('growth-active-$kind')), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });
}
