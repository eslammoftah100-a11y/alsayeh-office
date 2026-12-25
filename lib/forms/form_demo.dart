/// 1.25: قيم طلب تجربة لمراجعة الشكل (قراره 2026-12-23 21:19): كل الخانات مملوءة بالحد الأقصى للحروف.
/// بيانات الملف المسجلة تبقى كما هي، والناقص يُكتب نصاً وهمياً داخل الطلب فقط. لا أسماء أشخاص حقيقيين.
library;

import 'dart:math' as math;

import 'arabic_words.dart';
import 'form_dsl.dart';
import 'form_paint.dart';

const _words = ['نص', 'تجريبي', 'لمراجعة', 'شكل', 'الخانة', 'بالحد', 'الأقصى', 'للحروف', 'المسموح', 'بها', 'في', 'النموذج'];

/// نص عربي وهمي بطول [n] حرفاً تقريباً، بلا قطع كلمة.
String demoText(int n, {int seed = 0}) {
  final b = StringBuffer();
  var i = seed;
  while (true) {
    final w = _words[i % _words.length];
    final next = b.isEmpty ? w : '$b $w';
    if (next.length > n) break;
    b
      ..clear()
      ..write(next);
    i++;
  }
  if (b.isEmpty) return _words[seed % _words.length].substring(0, math.min(n, _words[seed % _words.length].length));
  return '$b';
}

String _digits(int n, String pattern) {
  final b = StringBuffer();
  while (b.length < n) {
    b.write(pattern);
  }
  return '$b'.substring(0, n);
}

/// المبلغ الذي تأخذ كتابته بالحروف أطول نص ضمن [n] حرفاً، وبحد 999999999.99.
String longestAmount(int n) => [
  for (final d in ['8', '7', '4']) ...[d * math.min(n, 9), if (n > 3) '${d * math.min(n - 3, 9)}.${d * 2}'],
].reduce((a, b) => amountText(b).length > amountText(a).length ? b : a);

/// قيم طلب تجربة للقالب [def]. [base] بيانات الملف (الملء التلقائي)، و[variant] يغيّر الاختيارات بين الطلبات.
FValues demoValues(FormDef def, Map<String, int> limits, FValues base, int variant) {
  final v = <String, dynamic>{};
  for (final e in base.entries) {
    final t = e.value is List ? e.value : '${e.value}'.trim();
    if (t is List ? t.isNotEmpty : (t as String).isNotEmpty) v[e.key] = t;
  }
  final inputs = def.inputs;
  // الاختيارات أولاً: منها تتحدد الخانات المشروطة (لجنة الطعن أو المحكمة)
  for (final i in inputs.where((i) => i.kind == FKind.choice)) {
    if (v.containsKey(i.key) || i.options.isEmpty) continue;
    v[i.key] = i.options[variant % i.options.length];
  }
  for (final (n, i) in inputs.indexed) {
    if (i.kind == FKind.choice || v.containsKey(i.key) || !fwhen(i.when, v)) continue;
    final rule = inputRule(i);
    final lim = limits[i.key];
    switch (i.kind) {
      case FKind.multi:
        v[i.key] = i.options.take(2).toList();
      case FKind.date:
        v[i.key] = '${10 + n % 18}/${1 + n % 12}/2026';
      case FKind.dayMonth:
        v[i.key] = i.key.toLowerCase().contains('end') ? '30/6' : '1/7';
      case FKind.year:
        v[i.key] = i.key.toLowerCase().contains('to') ? '2023' : '2020';
      case FKind.regNo:
        v[i.key] = '123456789';
      case FKind.amount:
        // الموسوعة: خانة لها «المبلغ بالحروف» تُجرَّب بأطول مبلغ مكتوب تقبله
        v[i.key] = def.amountWords.any((w) => w.amountKey == i.key) ? longestAmount(math.min(lim ?? 9, 15)) : _digits(math.min(lim ?? 9, 12), '9876543210');
      case FKind.number:
        v[i.key] = _digits(math.min(lim ?? 3, 6), '123456789');
      case FKind.long:
        v[i.key] = demoText(lim != null && lim < 4000 ? lim : 420);
      default:
        if (rule.digits) {
          final k = i.key;
          final m = lim ?? rule.fixedMax ?? 6;
          v[i.key] = k == 'phone' || k.endsWith('_phone')
              ? _digits(m, '01000000000')
              : (k.endsWith('_day') ? '30' : (k.endsWith('_month') ? '6' : _digits(m, rule.fixedMax == 14 ? '29001011234567' : '1234567890')));
          if (rule.extra.contains('/') && i.kind != FKind.dayMonth) v[i.key] = '${_digits(math.max(1, (m - 1) ~/ 2), '1234')}/${_digits(math.max(1, (m - 1) ~/ 2), '5678')}';
        } else {
          v[i.key] = demoText(lim ?? 40);
        }
    }
  }
  return v;
}
