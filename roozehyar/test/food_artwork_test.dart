import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/ui/theme.dart';
import 'package:roozehyar/ui/widgets/food_artwork.dart';

Widget _host(FoodArtwork artwork, {bool dark = false}) => MaterialApp(
  theme: dark ? AppTheme.dark() : AppTheme.light(),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(2), disableAnimations: true),
    child: Directionality(textDirection: TextDirection.rtl, child: child!),
  ),
  home: Scaffold(
    body: Center(
      child: Padding(padding: const EdgeInsets.all(16), child: artwork),
    ),
  ),
);

void main() {
  for (final dark in [false, true]) {
    testWidgets(
      'large-text landscape viewer preserves image and close action, dark=$dark',
      (tester) async {
        const label =
            'چلو و خورش خانگی با سبزیجات تازه و مخلفات سفره ایرانی '
            'برای یک وعده خوشمزه و خاطره‌انگیز با خانواده و دوستان '
            'همراه با ماست، سالاد، سبزی خوردن و نان تازه';
        await tester.binding.setSurfaceSize(const Size(800, 320));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final semantics = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            _host(
              const FoodArtwork(asset: 'food_chelo', label: label),
              dark: dark,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          await tester.tap(find.byType(FoodArtwork));
          await tester.pumpAndSettle();

          final viewer = find.byType(InteractiveViewer);
          final close = find.byTooltip('بستن تصویر');
          expect(viewer.hitTestable(), findsOneWidget);
          expect(tester.getSize(viewer).height, greaterThan(40));
          expect(close.hitTestable(), findsOneWidget);
          // Flutter combines the title and zoom hint in the dialog's semantics.
          // The entire name must remain present despite the visual ellipsis.
          expect(tester.getSemantics(find.text(label)).label, contains(label));
          expect(tester.takeException(), isNull);

          await tester.tap(close);
          await tester.pumpAndSettle();
          expect(find.byType(InteractiveViewer), findsNothing);
          expect(find.byType(FoodArtwork).hitTestable(), findsOneWidget);
          expect(tester.takeException(), isNull);
        } finally {
          semantics.dispose();
        }
      },
    );
  }

  testWidgets('food without artwork does not offer an empty image preview', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(const FoodArtwork(asset: null, label: 'غذای خانگی')),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.restaurant_rounded), findsOneWidget);
    expect(find.byIcon(Icons.open_in_full_rounded), findsNothing);
    await tester.tap(find.byType(FoodArtwork));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(find.byType(InteractiveViewer), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
