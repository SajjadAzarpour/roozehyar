/// Small offline index for suggestions while the user types. Prefix matches
/// are ranked ahead of tolerant spelling matches, even after the first letter.
library;

import '../../core/persian/fa.dart';
import '../food/food.dart';

class FoodSuggestionIndex {
  FoodSuggestionIndex(List<Food> foods)
    : _entries = [
        for (final food in foods)
          (
            food,
            {
              for (final name in [food.nameFa, ...food.aliases])
                Fa.normalize(name),
            }.where((name) => name.isNotEmpty).toList(),
          ),
      ];

  final List<(Food, List<String>)> _entries;

  List<Food> search(String query, {int limit = 8}) {
    final q = Fa.normalize(query);
    if (q.isEmpty || limit <= 0) return const [];
    final compactQuery = q.replaceAll(' ', '');
    final queryWords = q.split(' ');
    final scored = <(Food, double, int)>[];
    for (var index = 0; index < _entries.length; index++) {
      final (food, names) = _entries[index];
      var best = 0.0;
      for (final name in names) {
        final compactName = name.replaceAll(' ', '');
        double score;
        if (compactName == compactQuery) {
          score = 100;
        } else if (compactName.startsWith(compactQuery)) {
          score = 90 + compactQuery.length / compactName.length;
        } else if (_hasWordPrefixes(name, queryWords)) {
          score = 80 + compactQuery.length / compactName.length;
        } else if (compactQuery.length >= 2 &&
            compactName.contains(compactQuery)) {
          score = 70 + compactQuery.length / compactName.length;
        } else if (compactQuery.length >= 3) {
          final similarity = Fa.similarity(compactName, compactQuery);
          // Short prefixes must never be diluted with unrelated fuzzy foods.
          score = similarity >= 0.55 ? 40 + similarity : 0;
        } else {
          score = 0;
        }
        if (score > best) best = score;
      }
      if (best > 0) scored.add((food, best, index));
    }
    scored.sort((a, b) {
      final rank = b.$2.compareTo(a.$2);
      return rank == 0 ? a.$3.compareTo(b.$3) : rank;
    });
    return scored.take(limit).map((entry) => entry.$1).toList();
  }

  static bool _hasWordPrefixes(String name, List<String> queryWords) {
    final words = name.split(RegExp(r'[\s()،/]+'));
    for (var start = 0; start < words.length; start++) {
      if (start + queryWords.length > words.length) break;
      var match = true;
      for (var i = 0; i < queryWords.length; i++) {
        if (!words[start + i].startsWith(queryWords[i])) {
          match = false;
          break;
        }
      }
      if (match) return true;
    }
    return false;
  }
}

/// Keep the food being typed after a quantity or the latest connective phrase:
/// «دو قاشق بر» and «قورمه سبزی با ۱۰ قاشق بر» both suggest rice foods.
const _smartConnectors = {'با', 'همراه', 'کنار', 'بعد', 'و'};

/// The current suggestion only handles the last connected phrase. Preserve
/// earlier words verbatim so choosing rice never silently consumes the stew.
String smartFoodTextBeforeCurrentSuggestion(String input) {
  var connectorStart = -1;
  for (final word in RegExp(r'\S+').allMatches(input)) {
    if (_smartConnectors.contains(Fa.normalize(word.group(0)!))) {
      connectorStart = word.start;
    }
  }
  return connectorStart < 0 ? '' : input.substring(0, connectorStart).trim();
}

String smartFoodSuggestionQuery(String input, List<ServingUnit> units) {
  final words = Fa.normalize(input).split(' ');
  if (words.length == 1 && words.first.isEmpty) return '';
  var start = 0;
  for (var i = 0; i < words.length; i++) {
    if (_smartConnectors.contains(words[i])) start = i + 1;
  }
  final remaining = words.sublist(start);
  final unitNames = {
    for (final unit in units)
      for (final name in [unit.nameFa, ...unit.keywords]) Fa.normalize(name),
  };
  const fillers = {'کمی', 'یکم', 'یه', 'چند', 'دونه', 'عدد', 'دانه'};
  while (remaining.isNotEmpty) {
    final first = remaining.first;
    if (double.tryParse(first) != null ||
        FaNumbers.small.containsKey(first) ||
        FaNumbers.colloquial.containsKey(first) ||
        fillers.contains(first)) {
      remaining.removeAt(0);
      continue;
    }
    var unitLength = 0;
    for (var length = remaining.length.clamp(0, 4); length > 0; length--) {
      if (unitNames.contains(remaining.take(length).join(' '))) {
        unitLength = length;
        break;
      }
    }
    if (unitLength == 0) break;
    remaining.removeRange(0, unitLength);
  }
  return remaining.join(' ');
}
