import 'dart:convert';

import 'package:flutter/services.dart';

class WelcomeTip {
  const WelcomeTip({
    required this.id,
    required this.category,
    required this.text,
    this.sourceId,
  });

  final String id;
  final String category;
  final String text;
  final String? sourceId;

  factory WelcomeTip.fromJson(Map<String, dynamic> json) => WelcomeTip(
    id: _requiredString(json, 'id'),
    category: _requiredString(json, 'category'),
    text: _requiredString(json, 'text'),
    sourceId: json['sourceId'] is String
        ? (json['sourceId'] as String).trim()
        : null,
  );
}

class WelcomeTipSource {
  const WelcomeTipSource({
    required this.id,
    required this.titleFa,
    required this.url,
  });

  final String id;
  final String titleFa;
  final String url;

  factory WelcomeTipSource.fromJson(Map<String, dynamic> json) {
    final url = _requiredString(json, 'url');
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      throw const FormatException('Welcome tips need an HTTPS source.');
    }
    return WelcomeTipSource(
      id: _requiredString(json, 'id'),
      titleFa: _requiredString(json, 'titleFa'),
      url: url,
    );
  }
}

class WelcomeTipPair {
  const WelcomeTipPair({
    required this.motivation,
    required this.science,
    required this.source,
  });

  final WelcomeTip motivation;
  final WelcomeTip science;
  final WelcomeTipSource source;
}

class WelcomeTipCatalog {
  WelcomeTipCatalog({
    required List<WelcomeTip> motivation,
    required List<WelcomeTip> science,
    required List<WelcomeTipSource> sources,
  }) : motivation = List.unmodifiable(motivation),
       science = List.unmodifiable(science),
       sources = Map.unmodifiable({
         for (final source in sources) source.id: source,
       }) {
    for (final tips in [motivation, science]) {
      if (tips.isEmpty ||
          tips.map((tip) => tip.id).toSet().length != tips.length ||
          tips.map((tip) => tip.text).toSet().length != tips.length ||
          tips.any(
            (tip) => tip.id.isEmpty || tip.category.isEmpty || tip.text.isEmpty,
          )) {
        throw const FormatException(
          'Welcome tip IDs and texts must be unique.',
        );
      }
    }
    if (this.sources.length != sources.length ||
        science.any((tip) => !this.sources.containsKey(tip.sourceId))) {
      throw const FormatException('Every science tip needs its source.');
    }
  }

  final List<WelcomeTip> motivation;
  final List<WelcomeTip> science;
  final Map<String, WelcomeTipSource> sources;

  static Future<WelcomeTipCatalog> load({AssetBundle? bundle}) async {
    final assets = bundle ?? rootBundle;
    final data = await Future.wait([
      assets.loadString('assets/data/welcome_motivation_tips.json'),
      assets.loadString('assets/data/welcome_science_tips.json'),
      assets.loadString('assets/data/welcome_tip_sources.json'),
    ]);
    final motivations = _list(data[0]).map(WelcomeTip.fromJson).toList();
    final science = _list(data[1]).map(WelcomeTip.fromJson).toList();
    if (motivations.length != 500 || science.length != 500) {
      throw const FormatException(
        'The bundled bank needs 500 tips per category.',
      );
    }
    return WelcomeTipCatalog(
      motivation: motivations,
      science: science,
      sources: _list(data[2]).map(WelcomeTipSource.fromJson).toList(),
    );
  }
}

List<Map<String, dynamic>> _list(String json) {
  final value = jsonDecode(json);
  if (value is! List || value.any((item) => item is! Map<String, dynamic>)) {
    throw const FormatException('Welcome content must be a list of objects.');
  }
  return value.cast<Map<String, dynamic>>();
}

String _requiredString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('Missing welcome content field: $key');
  }
  return value.trim();
}
