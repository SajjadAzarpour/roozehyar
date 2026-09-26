// Airplane-mode acceptance run (spec §12 «offline verification», §13.1).
//
// Requires a real device or emulator:
//   flutter test integration_test/offline_acceptance_test.dart
// Turn the device's radios off (airplane mode) first — the whole point is
// that every step below succeeds with zero connectivity. The static part of
// this guarantee (no network APIs, INTERNET permission stripped) is already
// enforced by test/offline_guard_test.dart; this file exercises the live app.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/main.dart' as app;
import 'package:roozehyar/state/app_state.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('app boots and serves the full bundled dataset offline',
      (tester) async {
    app.main();
    await tester.pumpAndSettle(const Duration(seconds: 3));

    // The shell is up with no connectivity.
    expect(find.byType(MaterialApp), findsOneWidget);

    // The merged dataset (curated core + JSON shards) loads from bundled
    // assets alone, and every food is illustrated.
    final foods = await Store.loadFoods();
    expect(foods.length, greaterThanOrEqualTo(300));
    expect(foods.where((f) => f.image == null), isEmpty);

    // The state the UI consumes sees the same merged dataset.
    expect(AppState.foods.length, greaterThanOrEqualTo(300));
  });
}
