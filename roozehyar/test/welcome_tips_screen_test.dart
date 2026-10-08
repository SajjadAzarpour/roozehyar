import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/ui/theme.dart';
import 'package:roozehyar/domain/welcome/welcome_tip.dart';
import 'package:roozehyar/ui/screens/welcome_tips_screen.dart';

const _previewKey = ValueKey('welcome-preview');
const _capture = bool.fromEnvironment('UI_REVIEW_CAPTURE');
const _pair = WelcomeTipPair(
  motivation: WelcomeTip(
    id: 'welcome-motivation-test',
    category: 'motivation',
    text:
        'قرار نیست همه چیز کامل باشد؛ همین قدم کوچکی که امروز برمی‌داری ارزش دارد.',
  ),
  science: WelcomeTip(
    id: 'welcome-science-test',
    category: 'science',
    text: 'یک غذای آشنا را با حوصله بخور و به طعم و احساس سیری خودت توجه کن.',
    sourceId: 'test-source',
  ),
  source: WelcomeTipSource(
    id: 'test-source',
    titleFa: 'منبع آموزشی تغذیه و سلامت',
    url: 'https://example.org/nutrition-and-health',
  ),
);

Widget _host({
  required VoidCallback onContinue,
  bool dark = false,
  double scale = 1,
}) => RepaintBoundary(
  key: _previewKey,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: dark ? AppTheme.dark() : AppTheme.light(),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(scale), disableAnimations: true),
      child: Directionality(textDirection: TextDirection.rtl, child: child!),
    ),
    home: WelcomeTipsScreen(pair: _pair, onContinue: onContinue),
  ),
);

Future<void> _capturePreview(WidgetTester tester, String name) async {
  if (!_capture) return;
  final context = tester.element(find.byType(Scaffold).last);
  await tester.runAsync(() async {
    await Future.wait(
      tester
          .widgetList<Image>(find.byType(Image))
          .map((image) => precacheImage(image.image, context)),
    );
  });
  await tester.pump();
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(_previewKey),
    );
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final directory = Directory('build/ui_review')..createSync(recursive: true);
    await File(
      '${directory.path}/$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final copied = <String>[];

  setUpAll(() async {
    final fonts = FontLoader('Vazirmatn');
    for (final weight in ['Regular', 'Medium', 'Bold']) {
      fonts.addFont(rootBundle.load('assets/fonts/Vazirmatn-$weight.ttf'));
    }
    await fonts.load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });

  setUp(() {
    copied.clear();
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add((call.arguments as Map)['text'] as String);
      }
      return null;
    });
  });
  tearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );

  Future<void> mount(
    WidgetTester tester, {
    required VoidCallback onContinue,
    bool dark = false,
    double scale = 1,
    Size size = const Size(390, 844),
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
    await tester.pumpWidget(
      _host(onContinue: onContinue, dark: dark, scale: scale),
    );
    await tester.pumpAndSettle();
  }

  Future<void> reveal(WidgetTester tester, String key) async {
    await tester.scrollUntilVisible(
      find.byKey(ValueKey(key)),
      220,
      scrollable: find.descendant(
        of: find.byKey(const ValueKey('welcome-tips-scroll')),
        matching: find.byType(Scrollable),
      ),
      maxScrolls: 40,
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows the selected pair and continues immediately on demand', (
    tester,
  ) async {
    var continued = 0;
    await mount(tester, onContinue: () => continued++);
    expect(find.text('فستینو'), findsOneWidget);
    expect(continued, 0);
    await _capturePreview(tester, 'welcome-tips-light');
    await reveal(tester, 'welcome-motivation-text');
    expect(find.text(_pair.motivation.text), findsOneWidget);
    await reveal(tester, 'welcome-science-text');
    expect(find.text(_pair.science.text), findsOneWidget);
    expect(continued, 0);
    await _capturePreview(tester, 'welcome-tips-cards-light');
    final button = find.byKey(const ValueKey('welcome-continue'));
    expect(button.hitTestable(), findsOneWidget);
    await tester.tap(button);
    await tester.pump();
    expect(continued, 1);
    expect(copied, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('scientific source is selectable and can be copied', (
    tester,
  ) async {
    var continued = 0;
    await mount(tester, onContinue: () => continued++);
    await reveal(tester, 'welcome-science-source');
    await tester.tap(find.byKey(const ValueKey('welcome-science-source')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('welcome-source-dialog')), findsOneWidget);
    expect(
      tester
          .widget<SelectableText>(
            find.byKey(const ValueKey('welcome-source-url')),
          )
          .data,
      _pair.source.url,
    );
    await tester.tap(find.byKey(const ValueKey('welcome-copy-source')));
    await tester.pumpAndSettle();
    expect(copied, [_pair.source.url]);
    expect(find.byKey(const ValueKey('welcome-source-dialog')), findsNothing);
    expect(continued, 0);
    expect(tester.takeException(), isNull);
  });

  for (final dark in [false, true]) {
    testWidgets('large text fits a narrow ${dark ? 'dark' : 'light'} screen', (
      tester,
    ) async {
      await mount(
        tester,
        onContinue: () {},
        dark: dark,
        scale: 2,
        size: const Size(320, 700),
      );
      expect(tester.takeException(), isNull);
      await reveal(tester, 'welcome-motivation-text');
      expect(tester.takeException(), isNull);
      await reveal(tester, 'welcome-science-source');
      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey('welcome-continue')).hitTestable(),
        findsOneWidget,
      );
      await _capturePreview(
        tester,
        'welcome-tips-large-${dark ? 'dark' : 'light'}',
      );
      await tester.tap(find.byKey(const ValueKey('welcome-science-source')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('welcome-source-url')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _capturePreview(
        tester,
        'welcome-source-large-${dark ? 'dark' : 'light'}',
      );
      await tester.tap(find.text('بستن'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('welcome-source-dialog')), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
