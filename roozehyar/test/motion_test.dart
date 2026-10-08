import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/ui/motion.dart';

Widget _host(Widget child, {bool reduced = false, bool tickerEnabled = true}) {
  return MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: reduced),
      child: TickerMode(
        enabled: tickerEnabled,
        child: Scaffold(body: Center(child: child)),
      ),
    ),
  );
}

void main() {
  testWidgets('staggered content finishes at its original position', (
    tester,
  ) async {
    const item = FadeSlideIn(
      index: 3,
      dx: 12,
      dy: 18,
      child: SizedBox(width: 100, height: 60, child: Text('Card')),
    );
    await tester.pumpWidget(_host(item));
    final origin = tester.getTopLeft(find.text('Card'));
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.getTopLeft(find.text('Card')), origin);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pump(const Duration(milliseconds: 420));
    expect(tester.getTopLeft(find.text('Card')), origin - const Offset(12, 18));
    await tester.pumpAndSettle();
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('disposing delayed entrances cancels the pending animation', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(const FadeSlideIn(index: 5, child: Text('Card'))),
    );
    await tester.pumpWidget(_host(const SizedBox.shrink()));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('motion stays still when animations are disabled', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      _host(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const FadeSlideIn(index: 4, child: Text('Visible immediately')),
            const Floaty(child: Text('Floating label')),
            AnimatedNumberText(
              value: 8,
              builder: (_, value) => Text(value.toStringAsFixed(0)),
            ),
            PressScale(
              onTap: () => taps++,
              child: const SizedBox(width: 100, height: 60, child: Text('Tap')),
            ),
          ],
        ),
        reduced: true,
      ),
    );
    expect(find.text('Visible immediately'), findsOneWidget);
    expect(find.text('8'), findsOneWidget);
    final before = tester.getSize(find.text('Tap'));
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Tap')),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.getSize(find.text('Tap')), before);
    final scale = tester.widget<AnimatedScale>(find.byType(AnimatedScale));
    expect(scale.scale, 1);
    await gesture.up();
    await tester.pump();
    expect(taps, 1);
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('floating decorations stop when hidden or motion is reduced', (
    tester,
  ) async {
    const decoration = Floaty(child: Text('Decoration'));
    await tester.pumpWidget(_host(decoration));
    await tester.pump(const Duration(milliseconds: 650));
    expect(tester.binding.transientCallbackCount, greaterThan(0));

    await tester.pumpWidget(_host(decoration, tickerEnabled: false));
    await tester.pump();
    expect(tester.binding.transientCallbackCount, 0);

    await tester.pumpWidget(_host(decoration));
    await tester.pump(const Duration(milliseconds: 650));
    expect(tester.binding.transientCallbackCount, greaterThan(0));

    await tester.pumpWidget(_host(decoration, reduced: true));
    await tester.pump();
    expect(tester.binding.transientCallbackCount, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('press controls activate through enter and space', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      _host(PressScale(onTap: () => taps++, child: const Text('Action'))),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(taps, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(taps, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'celebrations accept an empty palette and remove their animation',
    (tester) async {
      await tester.pumpWidget(
        _host(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => Celebration.burst(
                context,
                count: 3,
                colors: const [],
                lifetime: const Duration(milliseconds: 120),
              ),
              child: const Text('Celebrate'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Celebrate'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.binding.transientCallbackCount, 0);
    },
  );

  testWidgets('reduced-motion celebrations do not schedule animation', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        Builder(
          builder: (context) => GestureDetector(
            onTap: () => Celebration.burst(context),
            child: const Text('Celebrate'),
          ),
        ),
        reduced: true,
      ),
    );
    await tester.tap(find.text('Celebrate'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(tester.binding.transientCallbackCount, 0);
  });
}
