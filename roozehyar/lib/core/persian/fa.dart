/// Persian text normalization + number parsing utilities used by the food
/// search and smart text-entry pipeline. Pure Dart, offline.
library;

class Fa {
  /// Normalize Persian/Arabic characters, digits, ZWNJ and whitespace so that
  /// matching is robust to `ي/ی`, `ك/ک`, Arabic-Indic digits, and نیم‌فاصله.
  static String normalize(String input) {
    final b = StringBuffer();
    for (final r in input.runes) {
      var c = r;
      // Arabic -> Persian variants
      if (c == 0x064A) {
        c = 0x06CC; // ي -> ی
      } else if (c == 0x0643) {
        c = 0x06A9; // ك -> ک
      }
      // Arabic + Persian digits -> latin
      if (c >= 0x0660 && c <= 0x0669) c = 0x30 + (c - 0x0660);
      if (c >= 0x06F0 && c <= 0x06F9) c = 0x30 + (c - 0x06F0);
      // Remove diacritics & tatweel; normalize ZWNJ/ZWJ/joiners to nothing,
      // other spaces to single space.
      if (c == 0x200C || c == 0x200D || c == 0x0640) continue; // ZWNJ/ZWJ/tatweel
      if (c == 0x200E || c == 0x200F || c == 0x202A || c == 0x202B ||
          c == 0x202C || c == 0x200B) {
        continue; // bidi/zero-width marks
      }
      if (c >= 0x064B && c <= 0x0652) continue; // harakat
      if (c == 0x0670) continue;
      if (c == 0x0649 || c == 0x064A) {
        c = 0x06CC; // ى ي -> ی
      }
      if (c == 0x0629) c = 0x0647; // ة -> ه
      if (c == 0x0622 || c == 0x0623 || c == 0x0625) c = 0x0627; // آ أ إ -> ا
      if (c == 0x0624) c = 0x0648; // ؤ -> و
      if (c == 0x0626) c = 0x06CC; // ئ -> ی
      if (c == 0x2010 || c == 0x2011 || c == 0x2012 || c == 0x2013 ||
          c == 0x2014) {
        c = 0x2D; // hyphen variants -> hyphen
      }
      if (c == 0x00A0 || c == 0x2009 || c == 0x202F) c = 0x20; // spaces
      b.writeCharCode(c);
    }
    var s = b.toString().toLowerCase();
    // Collapse whitespace (also treating ZWNJ-removed joins as word glue).
    s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
    return s;
  }

  /// Convert to latin digits for comparison (after normalize).
  static String toLatinDigits(String s) {
    final b = StringBuffer();
    for (final r in s.runes) {
      var c = r;
      if (c >= 0x0660 && c <= 0x0669) c = 0x30 + (c - 0x0660);
      if (c >= 0x06F0 && c <= 0x06F9) c = 0x30 + (c - 0x06F0);
      b.writeCharCode(c);
    }
    return b.toString();
  }

  static String toPersianDigits(String s) {
    const fa = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
    final b = StringBuffer();
    for (final r in s.runes) {
      var c = r;
      if (c >= 0x0660 && c <= 0x0669) c = 0x30 + (c - 0x0660);
      if (c >= 0x06F0 && c <= 0x06F9) c = 0x30 + (c - 0x06F0);
      if (c >= 0x30 && c <= 0x39) {
        b.write(fa[c - 0x30]);
      } else {
        b.writeCharCode(c);
      }
    }
    return b.toString();
  }

  /// Bigram Jaccard similarity in [0..1] — used for fuzzy food matching on
  /// normalized text. Works well for Persian typo tolerance.
  static double similarity(String a, String b) {
    if (a == b) return 1.0;
    final sa = _bigrams(a), sb = _bigrams(b);
    if (sa.isEmpty || sb.isEmpty) return 0.0;
    var inter = 0;
    for (final g in sa) {
      if (sb.contains(g)) inter++;
    }
    return (2.0 * inter) / (sa.length + sb.length);
  }

  static Set<String> _bigrams(String s) {
    final t = s.replaceAll(' ', '');
    if (t.length < 2) return {t};
    final out = <String>{};
    for (var i = 0; i < t.length - 1; i++) {
      out.add(t.substring(i, i + 2));
    }
    return out;
  }

  /// Levenshtein edit distance (bounded) for very short tokens.
  static int editDistance(String a, String b) {
    final m = a.length, n = b.length;
    if (m == 0) return n;
    if (n == 0) return m;
    var prev = List<int>.generate(n + 1, (i) => i);
    var cur = List<int>.filled(n + 1, 0);
    for (var i = 1; i <= m; i++) {
      cur[0] = i;
      for (var j = 1; j <= n; j++) {
        final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
        cur[j] = [prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost].reduce((x, y) => x < y ? x : y);
      }
      final tmp = prev;
      prev = cur;
      cur = tmp;
    }
    return prev[n];
  }
}

/// Colloquial Persian number words → numeric value.
class FaNumbers {
  static final Map<String, double> small = {
    'نصف': 0.5, 'یک': 1, 'دو': 2, 'سه': 3, 'چهار': 4, 'پنج': 5, 'شش': 6,
    'هفت': 7, 'هشت': 8, 'نه': 9, 'ده': 10, 'یازده': 11, 'دوازده': 12,
    'سیزده': 13, 'چهارده': 14, 'پانزده': 15, 'شونزده': 16, 'هفده': 17,
    'هجده': 18, 'نوزده': 19, 'بیست': 20, 'سی': 30, 'چهل': 40, 'پنجاه': 50,
    'شصت': 60, 'هفتاد': 70, 'هشتاد': 80, 'نود': 90, 'صد': 100,
    'دویست': 200, 'سیصد': 300, 'چهارصد': 400, 'پانصد': 500,
  };

  static final Map<String, double> colloquial = {
    'یه': 1, 'یکى': 1, 'یکی': 1, 'دوتا': 2, 'دونه': 1, 'دوونه': 2,
    'سه‌تا': 3, 'سه تا': 3, 'چند': 3, 'نصف': 0.5, 'یک‌عدد': 1,
  };
}
