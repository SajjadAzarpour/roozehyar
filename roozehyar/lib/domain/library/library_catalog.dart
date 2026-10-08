import 'dart:convert';

import 'package:flutter/services.dart';

import '../../core/persian/fa.dart';

class LibraryCategory {
  const LibraryCategory({
    required this.id,
    required this.titleFa,
    required this.description,
    required this.assetName,
  });

  final String id;
  final String titleFa;
  final String description;
  final String assetName;
}

const libraryCategories = <LibraryCategory>[
  LibraryCategory(
    id: 'nutrition',
    titleFa: 'تغذیه',
    description: 'شناخت غذا و مواد مغذی',
    assetName: 'persian_table_editorial_v1',
  ),
  LibraryCategory(
    id: 'balanced_diet',
    titleFa: 'رژیم متعادل',
    description: 'انتخاب‌های متنوع در سفره روزانه',
    assetName: 'persian_table_editorial_v1',
  ),
  LibraryCategory(
    id: 'weight_management',
    titleFa: 'مدیریت وزن',
    description: 'عادت‌های پایدار و هدف‌های واقع‌بینانه',
    assetName: 'goal_balance_stones',
  ),
  LibraryCategory(
    id: 'keto',
    titleFa: 'کتو و کم‌کربوهیدرات',
    description: 'مفاهیم، شواهد و احتیاط‌های کتو',
    assetName: 'learning_open_book_keto',
  ),
  LibraryCategory(
    id: 'fasting',
    titleFa: 'فستینگ',
    description: 'شناخت فست و محدودیت‌های فردی',
    assetName: 'persian_fasting_garden_v1',
  ),
  LibraryCategory(
    id: 'hydration',
    titleFa: 'آب و نوشیدنی‌ها',
    description: 'آب‌رسانی و شناخت نوشیدنی‌ها',
    assetName: 'persian_water_carafe_v1',
  ),
  LibraryCategory(
    id: 'food_safety',
    titleFa: 'ایمنی غذا',
    description: 'نگهداری و آماده‌سازی بهداشتی',
    assetName: 'grocery_basket',
  ),
  LibraryCategory(
    id: 'metabolic_health',
    titleFa: 'سلامت متابولیک',
    description: 'قند خون و مراقبت آگاهانه',
    assetName: 'health_shield_heart',
  ),
  LibraryCategory(
    id: 'exercise',
    titleFa: 'ورزش و حرکت',
    description: 'حرکت متناسب با توان و شرایط تو',
    assetName: 'missions_garden_steps',
  ),
  LibraryCategory(
    id: 'muscle_strength',
    titleFa: 'عضله‌سازی و قدرت',
    description: 'تمرین مقاومتی و حفظ عضلات',
    assetName: 'leaf_person_silhouette',
  ),
  LibraryCategory(
    id: 'recovery',
    titleFa: 'ریکاوری',
    description: 'استراحت و بازگشت به فعالیت',
    assetName: 'goal_balance_stones',
  ),
  LibraryCategory(
    id: 'sleep',
    titleFa: 'خواب',
    description: 'خواب، انرژی و عادت‌های شبانه',
    assetName: 'sleep_moon_cloud',
  ),
  LibraryCategory(
    id: 'heart_health',
    titleFa: 'سلامت قلب',
    description: 'شناخت عوامل سلامت قلب و عروق',
    assetName: 'health_shield_heart',
  ),
  LibraryCategory(
    id: 'digestive_health',
    titleFa: 'گوارش',
    description: 'شناخت دستگاه گوارش و علائم',
    assetName: 'herbal_tea_glass',
  ),
  LibraryCategory(
    id: 'bone_health',
    titleFa: 'استخوان و مفاصل',
    description: 'حرکت و مراقبت از استخوان‌ها',
    assetName: 'leaf_person_silhouette',
  ),
  LibraryCategory(
    id: 'conditions',
    titleFa: 'بیماری‌ها و مراقبت',
    description: 'آگاهی برای گفت‌وگو با پزشک',
    assetName: 'health_condition_icon_set',
  ),
];

class LibraryArticle {
  const LibraryArticle({
    required this.id,
    required this.category,
    required this.title,
    required this.summary,
    required this.body,
    required this.takeaway,
    required this.sourceIds,
  });

  final String id;
  final String category;
  final String title;
  final String summary;
  final String body;
  final String takeaway;
  final List<String> sourceIds;

  factory LibraryArticle.fromJson(Map<String, dynamic> json) {
    final rawSources = json['sourceIds'];
    if (rawSources is! List ||
        rawSources.isEmpty ||
        rawSources.any((id) => id is! String || id.trim().isEmpty)) {
      throw const FormatException('Library articles need source references.');
    }
    return LibraryArticle(
      id: _string(json, 'id'),
      category: _string(json, 'category'),
      title: _string(json, 'title'),
      summary: _string(json, 'summary'),
      body: _string(json, 'body'),
      takeaway: _string(json, 'takeaway'),
      sourceIds: List.unmodifiable(
        rawSources.cast<String>().map((id) => id.trim()),
      ),
    );
  }
}

class LibrarySource {
  const LibrarySource({
    required this.id,
    required this.titleFa,
    required this.url,
  });

  final String id;
  final String titleFa;
  final String url;

  factory LibrarySource.fromJson(Map<String, dynamic> json) => LibrarySource(
    id: _string(json, 'id'),
    titleFa: _string(json, 'titleFa'),
    url: _string(json, 'url'),
  );
}

/// Bundled original Persian summaries with explicit official source references.
/// A failed load is surfaced to the library screen, never the app's boot path.
class LibraryCatalog {
  LibraryCatalog({
    required List<LibraryArticle> articles,
    required List<LibrarySource> sources,
    List<LibraryCategory> categories = libraryCategories,
  }) : articles = List.unmodifiable(articles),
       categories = List.unmodifiable(categories),
       sources = Map.unmodifiable({
         for (final source in sources) source.id: source,
       }),
       _byId = Map.unmodifiable({
         for (final article in articles) article.id: article,
       }),
       _categories = Map.unmodifiable({
         for (final category in categories) category.id: category,
       }) {
    if (_byId.length != articles.length ||
        _categories.length != categories.length ||
        this.sources.length != sources.length ||
        articles.map((a) => Fa.normalize(a.title)).toSet().length !=
            articles.length ||
        articles.map((a) => Fa.normalize(a.body)).toSet().length !=
            articles.length) {
      throw const FormatException('Library IDs and content must be unique.');
    }
    for (final source in sources) {
      final uri = Uri.tryParse(source.url);
      if (source.id.trim().isEmpty ||
          source.titleFa.trim().isEmpty ||
          uri == null ||
          uri.scheme != 'https' ||
          uri.host.isEmpty ||
          uri.userInfo.isNotEmpty) {
        throw const FormatException('Library sources need safe HTTPS URLs.');
      }
    }
    for (final article in articles) {
      if (article.id.trim().isEmpty ||
          !_categories.containsKey(article.category) ||
          [
            article.title,
            article.summary,
            article.body,
            article.takeaway,
          ].any((s) => s.trim().isEmpty) ||
          article.sourceIds.isEmpty ||
          article.sourceIds.toSet().length != article.sourceIds.length ||
          article.sourceIds.any((id) => !this.sources.containsKey(id))) {
        throw const FormatException(
          'Invalid library article or source reference.',
        );
      }
    }
  }

  final List<LibraryArticle> articles;
  final List<LibraryCategory> categories;
  final Map<String, LibrarySource> sources;
  final Map<String, LibraryArticle> _byId;
  final Map<String, LibraryCategory> _categories;

  LibraryArticle? byId(String id) => _byId[id];
  LibraryCategory? category(String id) => _categories[id];

  static Future<LibraryCatalog> load({AssetBundle? bundle}) async {
    final assets = bundle ?? rootBundle;
    final data = await Future.wait([
      assets.loadString('assets/data/library_articles_nutrition.json'),
      assets.loadString('assets/data/library_articles_wellbeing.json'),
      assets.loadString('assets/data/library_sources_nutrition.json'),
      assets.loadString('assets/data/library_sources_wellbeing.json'),
    ]);
    final catalog = LibraryCatalog(
      articles: [
        ..._objects(data[0]),
        ..._objects(data[1]),
      ].map(LibraryArticle.fromJson).toList(),
      sources: [
        ..._objects(data[2]),
        ..._objects(data[3]),
      ].map(LibrarySource.fromJson).toList(),
    );
    if (catalog.articles.length != 400 ||
        !List.generate(
          400,
          (i) => 'article_${(i + 1).toString().padLeft(3, '0')}',
        ).every((id) => catalog.byId(id) != null) ||
        libraryCategories.any(
          (category) =>
              catalog.articles.where((a) => a.category == category.id).length !=
              25,
        )) {
      throw const FormatException(
        'Bundled library needs 400 articles in 16 categories.',
      );
    }
    return catalog;
  }
}

List<Map<String, dynamic>> _objects(String input) {
  final value = jsonDecode(input);
  if (value is! List || value.any((item) => item is! Map<String, dynamic>)) {
    throw const FormatException('Library content must be a list of objects.');
  }
  return value.cast<Map<String, dynamic>>();
}

String _string(Map<String, dynamic> json, String field) {
  final value = json[field];
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('Missing library field: $field');
  }
  return value.trim();
}
