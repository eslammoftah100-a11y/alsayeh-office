/// بحث موحد: تطبيع عربي (همزات، تاء مربوطة، ياء) وأرقام هندية، ومطابقة أرقام التسجيل بتجاهل المسافات والشرطات.
String normSearch(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    var c = String.fromCharCode(r);
    if (r >= 0x0660 && r <= 0x0669) {
      c = '${r - 0x0660}';
    } else if (r >= 0x06F0 && r <= 0x06F9) {
      c = '${r - 0x06F0}';
    } else {
      switch (c) {
        case 'أ':
        case 'إ':
        case 'آ':
          c = 'ا';
        case 'ة':
          c = 'ه';
        case 'ى':
          c = 'ي';
        case 'ـ':
          c = ' ';
        default:
          c = c.toLowerCase();
      }
    }
    b.write(c);
  }
  return b.toString();
}

String digitsOf(String s) => normSearch(s).replaceAll(RegExp(r'[^0-9]'), '');

/// هل الاستعلام «أرقام فقط» (مع مسافات أو شرطات)؟ فنطابقه كأرقام بتجاهل الفواصل.
bool isNumericQuery(String q) =>
    q.trim().isNotEmpty &&
    RegExp(r'^[0-9\s\-/.]+$').hasMatch(normSearch(q).trim());

/// مطابقة نص بالاستعلام. كل كلمات الاستعلام يجب أن تظهر (بأي ترتيب).
bool textMatches(String hay, String q) {
  final h = normSearch(hay);
  final words = normSearch(q)
      .trim()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty);
  if (words.isEmpty) return true;
  return words.every(h.contains);
}

/// مطابقة رقم (تسجيل، رقم ملف، تليفون…) بتجاهل المسافات والشرطات، وبأرقام جزئية.
bool digitsMatch(String hay, String q) {
  final d = digitsOf(q);
  if (d.isEmpty) return false;
  return digitsOf(hay).contains(d);
}

/// مدى الإبراز داخل النص الأصلي: قائمة (بداية، نهاية) للأجزاء المطابقة.
List<(int, int)> highlightRanges(String text, String q) {
  final out = <(int, int)>[];
  if (q.trim().isEmpty || text.isEmpty) return out;
  if (isNumericQuery(q)) {
    final d = digitsOf(q);
    if (d.isEmpty) return out;
    // خريطة بين مواضع الأرقام في النص الأصلي ومواضعها في سلسلة الأرقام.
    final pos = <int>[];
    final sb = StringBuffer();
    final chars = text.runes.map(String.fromCharCode).toList();
    var idx = 0;
    final offs = <int>[]; // بداية كل حرف في النص الأصلي (بالـUTF-16)
    for (final c in chars) {
      offs.add(idx);
      idx += c.length;
    }
    for (var i = 0; i < chars.length; i++) {
      final dd = digitsOf(chars[i]);
      if (dd.isNotEmpty) {
        pos.add(i);
        sb.write(dd);
      }
    }
    final ds = sb.toString();
    var from = 0;
    while (true) {
      final i = ds.indexOf(d, from);
      if (i < 0) break;
      final first = pos[i], last = pos[i + d.length - 1];
      out.add((offs[first], offs[last] + chars[last].length));
      from = i + d.length;
    }
    return out;
  }
  // نص: تطبيع حرف بحرف يحافظ على الأطوال.
  final h = normSearch(text);
  if (h.length != text.length) return out; // أحرف خارج BMP: لا نبرز
  for (final w in normSearch(
    q,
  ).trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty)) {
    var from = 0;
    while (true) {
      final i = h.indexOf(w, from);
      if (i < 0) break;
      out.add((i, i + w.length));
      from = i + w.length;
    }
  }
  out.sort((a, b) => a.$1.compareTo(b.$1));
  final merged = <(int, int)>[];
  for (final r in out) {
    if (merged.isNotEmpty && r.$1 <= merged.last.$2) {
      final l = merged.removeLast();
      merged.add((l.$1, r.$2 > l.$2 ? r.$2 : l.$2));
    } else {
      merged.add(r);
    }
  }
  return merged;
}
