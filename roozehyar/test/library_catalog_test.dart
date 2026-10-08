import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/domain/library/library_catalog.dart';

LibraryArticle _article({
  String id = 'article_001',
  String title = 'یک انتخاب غذایی',
  String body = 'مطلب کوتاه درباره انتخاب غذای متناسب با شرایط.',
  String category = 'nutrition',
  List<String> sources = const ['official'],
}) => LibraryArticle(
  id: id,
  category: category,
  title: title,
  summary: 'خلاصه مطلب برای مطالعه شخصی',
  body: body,
  takeaway: 'انتخاب متناسب با شرایط فردی مهم است.',
  sourceIds: sources,
);

const _source = LibrarySource(
  id: 'official',
  titleFa: 'منبع معتبر',
  url: 'https://www.who.int/',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('catalog resolves article/category/source without reordering IDs', () {
    final catalog = LibraryCatalog(
      articles: [_article(id: 'article_007')],
      sources: [_source],
    );
    expect(catalog.byId('article_007')!.title, 'یک انتخاب غذایی');
    expect(catalog.byId('article_001'), isNull);
    expect(catalog.category('nutrition')!.titleFa, 'تغذیه');
    expect(catalog.sources['official']!.url, startsWith('https://'));
    expect(() => catalog.articles.clear(), throwsUnsupportedError);
  });

  test(
    'catalog rejects normalized duplicate titles and duplicate IDs/body',
    () {
      expect(
        () => LibraryCatalog(
          articles: [
            _article(),
            _article(title: 'عنوان دیگر', body: 'متن مستقل دیگر'),
          ],
          sources: [_source],
        ),
        throwsFormatException,
      );
      expect(
        () => LibraryCatalog(
          articles: [
            _article(title: 'انتخاب کیتو'),
            _article(
              id: 'article_002',
              title: 'انتخاب كيتو',
              body: 'متن مستقل دیگر',
            ),
          ],
          sources: [_source],
        ),
        throwsFormatException,
      );
      expect(
        () => LibraryCatalog(
          articles: [
            _article(),
            _article(id: 'article_002', title: 'عنوان دیگر'),
          ],
          sources: [_source],
        ),
        throwsFormatException,
      );
    },
  );

  test(
    'catalog rejects missing sources, unknown categories and unsafe URLs',
    () {
      expect(
        () => LibraryCatalog(
          articles: [
            _article(sources: ['missing']),
          ],
          sources: [_source],
        ),
        throwsFormatException,
      );
      expect(
        () => LibraryCatalog(
          articles: [_article(category: 'unknown')],
          sources: [_source],
        ),
        throwsFormatException,
      );
      for (final url in [
        'http://www.who.int/',
        'javascript:alert(1)',
        'https://user:password@example.com/',
      ]) {
        expect(
          () => LibraryCatalog(
            articles: [_article()],
            sources: [LibrarySource(id: 'official', titleFa: 'منبع', url: url)],
          ),
          throwsFormatException,
        );
      }
    },
  );

  test(
    'loader rejects malformed, absent and incomplete content banks',
    () async {
      await expectLater(
        LibraryCatalog.load(bundle: _JsonBundle('{broken')),
        throwsFormatException,
      );
      await expectLater(
        LibraryCatalog.load(bundle: _JsonBundle('[]')),
        throwsFormatException,
      );
      expect(
        () => LibraryArticle.fromJson({
          'id': 'article_001',
          'sourceIds': [''],
        }),
        throwsFormatException,
      );
    },
  );

  test(
    'shipped library contains400 short attributed articles across16 topics',
    () async {
      final catalog = await LibraryCatalog.load();
      expect(catalog.articles.length, 400);
      expect(catalog.categories.length, 16);
      for (final category in catalog.categories) {
        expect(
          catalog.articles.where((a) => a.category == category.id).length,
          25,
        );
      }
      for (final article in catalog.articles) {
        expect(article.body, isNot(contains('\uFFFD')));
        expect(
          article.body.split(RegExp(r'\s+')).length,
          inInclusiveRange(25, 90),
        );
        expect(article.sourceIds.every(catalog.sources.containsKey), isTrue);
      }
    },
  );
}

class _JsonBundle extends CachingAssetBundle {
  _JsonBundle(this.value);
  final String value;
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(Uint8List.fromList(utf8.encode(value)));
  @override
  Future<String> loadString(String key, {bool cache = true}) async => value;
}
