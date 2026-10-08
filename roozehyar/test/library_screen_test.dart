import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/jalali/jalali.dart';
import 'package:roozehyar/core/ui/theme.dart';
import 'package:roozehyar/data/models.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/domain/library/library_catalog.dart';
import 'package:roozehyar/state/app_state.dart';
import 'package:roozehyar/ui/screens/library_article_screen.dart';
import 'package:roozehyar/ui/screens/library_screen.dart';
import 'package:roozehyar/ui/screens/more_screen.dart';
import 'package:roozehyar/ui/widgets/common.dart';

const _previewKey = ValueKey('library-preview');
const _capture = bool.fromEnvironment('UI_REVIEW_CAPTURE');
const _source = LibrarySource(
  id: 'nhs',
  titleFa: 'راهنمای تغذیه سرویس سلامت بریتانیا',
  url: 'https://www.nhs.uk/live-well/eat-well/',
);
const _articles = [
  LibraryArticle(
    id: 'a',
    category: 'nutrition',
    title: 'فیبر و تنوع در سفره',
    summary: 'فیبر بخشی از غذاهای گیاهی است.',
    body:
        'سبزی‌ها، حبوبات و غلات کامل می‌توانند بخشی از یک سفره متنوع باشند. '
        'با شناخت مواد غذایی می‌توانی انتخاب‌های روزانه‌ات را بهتر بررسی کنی.',
    takeaway: 'شناخت غذا را با یک انتخاب کوچک آغاز کن.',
    sourceIds: ['nhs'],
  ),
  LibraryArticle(
    id: 'b',
    category: 'keto',
    title: 'کتو و پرسش‌های فردی',
    summary: 'رژیم کتو برای همه مناسب نیست.',
    body:
        'تغییر بزرگ رژیم به شرایط سلامت، داروها و نیازهای فردی وابسته است. '
        'قبل از حذف گروه‌های غذایی، درباره شرایط خودت با متخصص گفت‌وگو کن.',
    takeaway: 'یک نام رژیم، همه نیازهای بدن تو را توضیح نمی‌دهد.',
    sourceIds: ['nhs'],
  ),
  LibraryArticle(
    id: 'c',
    category: 'nutrition',
    title: 'پروتئین در وعده روزانه',
    summary: 'مواد غذایی مختلف نقش‌های متفاوتی دارند.',
    body:
        'پروتئین یکی از مواد مغذی در غذاست. مقدار مناسب هر فرد به شرایط '
        'او وابسته است و بررسی کل الگوی غذا از یک ماده جداگانه مهم‌تر است.',
    takeaway: 'به مجموعه وعده‌ها توجه کن.',
    sourceIds: ['nhs'],
  ),
];

final _catalog = LibraryCatalog(articles: _articles, sources: [_source]);

/// Hold the actual disk acknowledgement so the pending UI is deterministic.
class _DelayedWriteFile extends Fake implements File {
  _DelayedWriteFile(this.delegate, this.started, this.release);

  final File delegate;
  final Completer<void> started;
  final Future<void> release;

  @override
  String get path => delegate.path;

  @override
  Future<File> writeAsString(
    String contents, {
    FileMode mode = FileMode.write,
    Encoding encoding = utf8,
    bool flush = false,
  }) async {
    started.complete();
    await release;
    return delegate.writeAsString(
      contents,
      mode: mode,
      encoding: encoding,
      flush: flush,
    );
  }

  @override
  Future<File> rename(String newPath) => delegate.rename(newPath);
}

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
  late Directory directory;
  late AppState state;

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

  setUp(() async {
    directory = Directory.systemTemp.createTempSync('fastino_library_ui');
    Store.dirOverride = directory;
    state = await AppState.boot(libraryCatalog: _catalog);
    state.data = state.data.copyWith(onboarded: true);
    copied.clear();
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add((call.arguments as Map)['text'] as String);
      }
      return null;
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    state.dispose();
    Store.dirOverride = null;
    directory.deleteSync(recursive: true);
  });

  void uiTest(String name, Future<void> Function(WidgetTester) body) {
    testWidgets(name, (tester) async {
      try {
        await body(tester);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await tester.binding.setSurfaceSize(null);
      }
    });
  }

  Future<void> mount(
    WidgetTester tester,
    Widget screen, {
    bool dark = false,
    double scale = 1,
    Size size = const Size(390, 844),
  }) async {
    await tester.binding.setSurfaceSize(size);
    await tester.pumpWidget(
      RepaintBoundary(
        key: _previewKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: dark ? AppTheme.dark() : AppTheme.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(scale),
              disableAnimations: true,
            ),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: child!,
            ),
          ),
          home: AppScope(state: state, child: screen),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> reveal(
    WidgetTester tester,
    String key, {
    bool reader = false,
  }) async {
    final scrollable = find
        .descendant(
          of: find.byKey(
            ValueKey(reader ? 'library-article-scroll' : 'library-list'),
          ),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.byKey(ValueKey(key)),
      220,
      scrollable: scrollable,
      maxScrolls: 50,
    );
    await tester.pumpAndSettle();
  }

  uiTest(
    'shipped library opens from menu and missions and records a real article',
    (tester) async {
      final catalog = (await tester.runAsync(() => LibraryCatalog.load()))!;
      state.dispose();
      state = (await tester.runAsync(
        () => AppState.boot(libraryCatalog: catalog),
      ))!;
      state.data = state.data.copyWith(onboarded: true);
      await mount(tester, const MoreScreen());
      await tester.enterText(
        find.byKey(const ValueKey('menu-search')),
        'کتابخانه',
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('کتابخانه سلامت'));
      await tester.runAsync(() async {
        await tester.tap(find.text('کتابخانه سلامت'));
        await tester.pump();
        await LibraryCatalog.load();
      });
      await tester.pumpAndSettle();
      expect(find.text('۰ از ۴۰۰ مطلب خوانده شده'), findsOneWidget);
      await _capturePreview(tester, 'library-light');
      await reveal(tester, 'library-article-article_001');
      await tester.tap(
        find.byKey(const ValueKey('library-article-article_001')),
      );
      await tester.pumpAndSettle();
      expect(find.text(catalog.byId('article_001')!.title), findsOneWidget);
      await _capturePreview(tester, 'library-reader-light');
      final button = find.byKey(const ValueKey('library-mark-read'));
      await tester.runAsync(() async {
        await tester.tap(button);
        await state.flushLibraryReading();
      });
      await tester.pumpAndSettle();
      expect(state.hasReadLibraryArticleToday('article_001'), isTrue);
      expect(state.xp, 12);
      expect(tester.widget<FilledButton>(button).onPressed, isNull);
      expect(tester.takeException(), isNull);
      Navigator.of(tester.element(button)).pop();
      await tester.pumpAndSettle();
      Navigator.of(
        tester.element(find.byKey(const ValueKey('library-screen'))),
      ).pop();
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('menu-search')),
        'ماموریت',
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('ماموریت‌ها و جوایز'));
      await tester.tap(find.text('ماموریت‌ها و جوایز'));
      await tester.pumpAndSettle();
      final scrollable = find
          .descendant(
            of: find.byKey(const ValueKey('missions-list')),
            matching: find.byType(Scrollable),
          )
          .first;
      final openLibrary = find.byKey(const ValueKey('missions-open-library'));
      await tester.scrollUntilVisible(openLibrary, 260, scrollable: scrollable);
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(openLibrary);
        await tester.pump();
        await LibraryCatalog.load();
      });
      await tester.pumpAndSettle();
      expect(find.text('۱ از ۴۰۰ مطلب خوانده شده'), findsOneWidget);
      expect(
        state.todaysMissions().singleWhere((m) => m.id == 'read_article').done,
        isTrue,
      );
      expect(tester.takeException(), isNull);
    },
  );

  uiTest(
    'search normalizes Persian and category filters combine with reading status',
    (tester) async {
      await tester.runAsync(() => state.markLibraryArticleRead('c'));
      await mount(tester, LibraryScreen(catalog: _catalog));
      expect(find.text('۱ از ۳ مطلب خوانده شده'), findsOneWidget);
      await reveal(tester, 'library-search');
      await tester.enterText(
        find.byKey(const ValueKey('library-search')),
        'كـتو',
      );
      await tester.pumpAndSettle();
      await reveal(tester, 'library-article-b');
      expect(find.byKey(const ValueKey('library-article-b')), findsOneWidget);
      expect(find.byKey(const ValueKey('library-article-a')), findsNothing);
      await tester.ensureVisible(
        find.byKey(const ValueKey('library-search-clear')),
      );
      await tester.tap(find.byKey(const ValueKey('library-search-clear')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('library-category-nutrition')),
      );
      await tester.tap(
        find.byKey(const ValueKey('library-category-nutrition')),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('library-filter-read')),
      );
      await tester.tap(find.byKey(const ValueKey('library-filter-read')));
      await tester.pumpAndSettle();
      await reveal(tester, 'library-article-c');
      expect(find.byKey(const ValueKey('library-article-c')), findsOneWidget);
      expect(find.byKey(const ValueKey('library-article-a')), findsNothing);
      expect(find.byKey(const ValueKey('library-article-b')), findsNothing);
      expect(find.text('خوانده شده ✓'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  uiTest('empty search offers a reset that restores the bookshelf', (
    tester,
  ) async {
    await mount(tester, LibraryScreen(catalog: _catalog));
    await reveal(tester, 'library-search');
    await tester.enterText(
      find.byKey(const ValueKey('library-search')),
      'هیچمطلبنیست',
    );
    await tester.pumpAndSettle();
    await reveal(tester, 'library-empty');
    expect(find.byKey(const ValueKey('library-empty')), findsOneWidget);
    await tester.tap(find.text('نمایش همه مطالب'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('library-empty')), findsNothing);
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('library-search')))
          .controller!
          .text,
      isEmpty,
    );
    expect(find.text('۳ مطلب برای مطالعه'), findsOneWidget);
  });

  uiTest('load failure remains recoverable and retry opens the catalog', (
    tester,
  ) async {
    var attempts = 0;
    await mount(
      tester,
      LibraryScreen(
        catalogLoader: () async {
          attempts++;
          if (attempts == 1) throw const FormatException('invalid fixture');
          return _catalog;
        },
      ),
    );
    expect(find.byKey(const ValueKey('library-load-error')), findsOneWidget);
    await tester.tap(find.text('تلاش دوباره'));
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(find.byKey(const ValueKey('library-load-error')), findsNothing);
    expect(find.text('۰ از ۳ مطلب خوانده شده'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  uiTest(
    'reader acknowledges a nonsequential article once and completes daily mission',
    (tester) async {
      await mount(
        tester,
        LibraryArticleScreen(article: _articles.last, catalog: _catalog),
      );
      final button = find.byKey(const ValueKey('library-mark-read'));
      expect(button.hitTestable(), findsOneWidget);
      final priorXp = state.xp;
      await tester.runAsync(() async {
        await tester.tap(button);
        await state.flushLibraryReading();
      });
      await tester.pumpAndSettle();
      expect(state.hasReadLibraryArticle('c'), isTrue);
      expect(state.hasReadLibraryArticle('a'), isFalse);
      expect(state.libraryReadCount, 1);
      expect(state.xp, priorXp + 12);
      expect(
        state
            .todaysMissions()
            .singleWhere((mission) => mission.id == 'read_article')
            .done,
        isTrue,
      );
      expect(tester.widget<FilledButton>(button).onPressed, isNull);
      expect(find.text('امروز خوانده شد'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  uiTest('reader surfaces persistence failure and allows a successful retry', (
    tester,
  ) async {
    await mount(
      tester,
      LibraryArticleScreen(article: _articles.first, catalog: _catalog),
    );
    final badPath = '${directory.path}/not-a-directory';
    File(badPath).writeAsStringSync('blocked');
    Store.dirOverride = Directory(badPath);
    final button = find.byKey(const ValueKey('library-mark-read'));
    await tester.runAsync(() async {
      await tester.tap(button);
      await state.flushLibraryReading();
    });
    await tester.pumpAndSettle();
    expect(state.hasReadLibraryArticle('a'), isFalse);
    expect(
      find.text('مطالعه ذخیره نشد؛ دوباره «خواندم» را بزن.'),
      findsOneWidget,
    );
    expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
    Store.dirOverride = directory;
    await tester.runAsync(() async {
      await tester.tap(button);
      await state.flushLibraryReading();
    });
    await tester.pumpAndSettle();
    expect(state.hasReadLibraryArticleToday('a'), isTrue);
    expect(tester.takeException(), isNull);
  });

  uiTest('reader confirms reading only after the pending disk write succeeds', (
    tester,
  ) async {
    await mount(
      tester,
      LibraryArticleScreen(article: _articles.first, catalog: _catalog),
    );
    final dataFile = File('${directory.path}/roozehyar.data.v1.json');
    final temporaryFile = File('${dataFile.path}.tmp');
    final button = find.byKey(const ValueKey('library-mark-read'));
    await tester.runAsync(() async {
      final writeStarted = Completer<void>();
      final releaseWrite = Completer<void>();
      final delayedFile = _DelayedWriteFile(
        temporaryFile,
        writeStarted,
        releaseWrite.future,
      );
      await IOOverrides.runZoned(
        () async {
          try {
            await tester.tap(button);
            await writeStarted.future.timeout(const Duration(seconds: 5));
            await tester.pump();
            // The state already contains the optimistic reading, but the
            // reader must wait for the write before announcing success.
            expect(state.hasReadLibraryArticleToday('a'), isTrue);
            expect(find.text('در حال ثبت…'), findsOneWidget);
            expect(
              find.text('در حال ذخیره مطالعه برای ماموریت امروز…'),
              findsOneWidget,
            );
            expect(find.text('امروز خوانده شد'), findsNothing);
            expect(find.text('امروز خوانده شد ✓'), findsNothing);
            expect(
              find.text('مطالعه‌ات برای ماموریت امروز ثبت شد.'),
              findsNothing,
            );
            expect(
              find.byKey(const ValueKey('library-reader-status')),
              findsNothing,
            );
            expect(tester.widget<FilledButton>(button).onPressed, isNull);
          } finally {
            releaseWrite.complete();
            await state.flushLibraryReading();
          }
        },
        createFile: (path) {
          if (path == temporaryFile.path) return delayedFile;
          if (path == dataFile.path) return dataFile;
          throw StateError('Unexpected file during reading save: $path');
        },
      );
    });
    await tester.pumpAndSettle();
    expect(find.text('در حال ثبت…'), findsNothing);
    expect(find.text('امروز خوانده شد'), findsOneWidget);
    expect(find.text('مطالعه‌ات برای ماموریت امروز ثبت شد.'), findsOneWidget);
    final savedJson = (await tester.runAsync(
      () async =>
          jsonDecode(await dataFile.readAsString()) as Map<String, dynamic>,
    ))!;
    expect(savedJson['libraryReadDates'], {'a': todayKey()});
    expect(tester.takeException(), isNull);
  });

  uiTest(
    'official sources are selectable and copyable without opening a browser',
    (tester) async {
      await mount(
        tester,
        LibraryArticleScreen(article: _articles.first, catalog: _catalog),
      );
      await reveal(tester, 'library-reader-body', reader: true);
      expect(
        tester
            .widget<SelectableText>(
              find.byKey(const ValueKey('library-reader-body')),
            )
            .data,
        _articles.first.body,
      );
      await reveal(tester, 'library-sources', reader: true);
      await tester.tap(find.byKey(const ValueKey('library-sources')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<SelectableText>(
              find.byKey(const ValueKey('library-source-url-nhs')),
            )
            .data,
        _source.url,
      );
      await tester.tap(find.byKey(const ValueKey('library-copy-source-nhs')));
      await tester.pumpAndSettle();
      expect(copied, [_source.url]);
      final feedback = find.byKey(const ValueKey('library-copy-feedback-nhs'));
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('library-source-dialog')),
          matching: feedback,
        ),
        findsOneWidget,
      );
      expect(tester.widget<Semantics>(feedback).properties.liveRegion, isTrue);
      expect(find.text('پیوند منبع کپی شد.').hitTestable(), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      expect(state.libraryReadCount, 0);
      await tester.tap(find.text('بستن'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  uiTest('clipboard failure stays visible in the narrow dialog and can retry', (
    tester,
  ) async {
    var failCopy = true;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        if (failCopy) throw PlatformException(code: 'clipboard-unavailable');
        copied.add((call.arguments as Map)['text'] as String);
      }
      return null;
    });
    await mount(
      tester,
      LibraryArticleScreen(article: _articles.first, catalog: _catalog),
      dark: true,
      scale: 2,
      size: const Size(320, 700),
    );
    await reveal(tester, 'library-sources', reader: true);
    await tester.tap(find.byKey(const ValueKey('library-sources')));
    await tester.pumpAndSettle();
    final copy = find.byKey(const ValueKey('library-copy-source-nhs'));
    await tester.ensureVisible(copy);
    await tester.tap(copy);
    await tester.pumpAndSettle();
    final feedback = find.byKey(const ValueKey('library-copy-feedback-nhs'));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('library-source-dialog')),
        matching: feedback,
      ),
      findsOneWidget,
    );
    expect(tester.widget<Semantics>(feedback).properties.liveRegion, isTrue);
    expect(
      find.text('کپی نشد؛ پیوند را لمس و کپی کن.').hitTestable(),
      findsOneWidget,
    );
    expect(copied, isEmpty);
    expect(find.byType(SnackBar), findsNothing);
    expect(tester.takeException(), isNull);
    await _capturePreview(tester, 'library-source-copy-error-large-dark');
    failCopy = false;
    await tester.ensureVisible(copy);
    await tester.tap(copy);
    await tester.pumpAndSettle();
    expect(copied, [_source.url]);
    expect(find.text('پیوند منبع کپی شد.').hitTestable(), findsOneWidget);
    expect(find.byKey(const ValueKey('library-source-dialog')), findsOneWidget);
    expect(state.libraryReadCount, 0);
    expect(tester.takeException(), isNull);
  });

  uiTest(
    '400 articles use lazy cards instead of constructing the entire bank',
    (tester) async {
      final catalog = LibraryCatalog(
        articles: [
          for (var index = 0; index < 400; index++)
            LibraryArticle(
              id: 'lazy-$index',
              category: 'nutrition',
              title: 'مطلب $index',
              summary: 'یک توضیح کوتاه برای $index',
              body: 'متن مستقل $index',
              takeaway: 'نکته $index',
              sourceIds: ['nhs'],
            ),
        ],
        sources: [_source],
      );
      await mount(tester, LibraryScreen(catalog: catalog));
      await reveal(tester, 'library-article-lazy-0');
      expect(
        find.byKey(const ValueKey('library-article-lazy-0')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('library-article-lazy-399')),
        findsNothing,
      );
      expect(find.byType(InkWell).evaluate().length, lessThan(45));
      expect(tester.takeException(), isNull);
    },
  );

  for (final dark in [false, true]) {
    uiTest('large text keeps library and reader usable on320px, dark=$dark', (
      tester,
    ) async {
      await mount(
        tester,
        LibraryScreen(catalog: _catalog),
        dark: dark,
        scale: 2,
        size: const Size(320, 700),
      );
      expect(tester.takeException(), isNull);
      await _capturePreview(tester, 'library-large-${dark ? 'dark' : 'light'}');
      await reveal(tester, 'library-search');
      await reveal(tester, 'library-article-b');
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const ValueKey('library-article-b')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('library-article-screen')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('library-mark-read')).hitTestable(),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await _capturePreview(
        tester,
        'library-reader-large-${dark ? 'dark' : 'light'}',
      );
      await reveal(tester, 'library-sources', reader: true);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const ValueKey('library-sources')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('library-source-url-nhs')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await _capturePreview(
        tester,
        'library-source-large-${dark ? 'dark' : 'light'}',
      );
      final copy = find.byKey(const ValueKey('library-copy-source-nhs'));
      await tester.ensureVisible(copy);
      await tester.tap(copy);
      await tester.pumpAndSettle();
      expect(find.text('پیوند منبع کپی شد.').hitTestable(), findsOneWidget);
      expect(
        tester
            .widget<Semantics>(
              find.byKey(const ValueKey('library-copy-feedback-nhs')),
            )
            .properties
            .liveRegion,
        isTrue,
      );
      expect(
        find.byKey(const ValueKey('library-source-dialog')),
        findsOneWidget,
      );
      expect(find.byType(SnackBar), findsNothing);
      expect(tester.takeException(), isNull);
      await _capturePreview(
        tester,
        'library-source-copy-large-${dark ? 'dark' : 'light'}',
      );
    });
  }

  uiTest(
    'resume refresh enables a previously read article for a new daily mission',
    (tester) async {
      state.data = state.data.copyWith(libraryReadDates: {'a': todayKey()});
      await mount(
        tester,
        LibraryArticleScreen(article: _articles.first, catalog: _catalog),
      );
      final button = find.byKey(const ValueKey('library-mark-read'));
      expect(tester.widget<FilledButton>(button).onPressed, isNull);
      final yesterday = JalaliDate.fromGregorian(
        DateTime.now().subtract(const Duration(days: 1)),
      ).key;
      state.data = state.data.copyWith(libraryReadDates: {'a': yesterday});
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
      expect(find.text('امروز هم خواندم'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
