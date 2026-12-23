/// كتابة المبالغ بالحروف العربية: «فقط ألف وثلاثون جنيهاً مصرياً لا غير».
library;

const _ones = [
  '',
  'واحد',
  'اثنان',
  'ثلاثة',
  'أربعة',
  'خمسة',
  'ستة',
  'سبعة',
  'ثمانية',
  'تسعة',
  'عشرة',
  'أحد عشر',
  'اثنا عشر',
  'ثلاثة عشر',
  'أربعة عشر',
  'خمسة عشر',
  'ستة عشر',
  'سبعة عشر',
  'ثمانية عشر',
  'تسعة عشر',
];
const _tens = [
  '',
  '',
  'عشرون',
  'ثلاثون',
  'أربعون',
  'خمسون',
  'ستون',
  'سبعون',
  'ثمانون',
  'تسعون',
];
const _hundreds = [
  '',
  'مائة',
  'مائتان',
  'ثلاثمائة',
  'أربعمائة',
  'خمسمائة',
  'ستمائة',
  'سبعمائة',
  'ثمانمائة',
  'تسعمائة',
];

/// 0..999 بالحروف.
String _under1000(int n) {
  final parts = <String>[];
  final h = n ~/ 100, r = n % 100;
  if (h > 0) parts.add(_hundreds[h]);
  if (r > 0) {
    if (r < 20) {
      parts.add(_ones[r]);
    } else {
      final o = r % 10, t = r ~/ 10;
      parts.add(o > 0 ? '${_ones[o]} و${_tens[t]}' : _tens[t]);
    }
  }
  return parts.join(' و');
}

/// مجموعة آلاف/ملايين/مليارات بصيغها.
String _scale(int n, String one, String two, String plural, String acc) {
  if (n == 1) return one;
  if (n == 2) return two;
  if (n >= 3 && n <= 10) return '${_under1000(n)} $plural';
  return '${_under1000(n)} $acc';
}

/// عدد صحيح بالحروف.
String numberInWords(int n) {
  if (n == 0) return 'صفر';
  final parts = <String>[];
  final b = n ~/ 1000000000, mi = (n ~/ 1000000) % 1000, th = (n ~/ 1000) % 1000;
  final r = n % 1000;
  if (b > 0) parts.add(_scale(b, 'مليار', 'ملياران', 'مليارات', 'مليار'));
  if (mi > 0) parts.add(_scale(mi, 'مليون', 'مليونان', 'ملايين', 'مليون'));
  if (th > 0) parts.add(_scale(th, 'ألف', 'ألفان', 'آلاف', 'ألف'));
  if (r > 0) parts.add(_under1000(r));
  return parts.join(' و');
}

/// مبلغ بالأرقام (قد يحوي فواصل وأرقاماً عربية وكسوراً) إلى «فقط … جنيهاً مصرياً لا غير».
String amountInWords(String v) {
  const ar = '٠١٢٣٤٥٦٧٨٩';
  var t = v.trim();
  for (var i = 0; i < 10; i++) {
    t = t.replaceAll(ar[i], '$i');
  }
  t = t.replaceAll('٫', '.').replaceAll(RegExp(r'[^0-9.]'), '');
  if (t.isEmpty) return '';
  final d = double.tryParse(t);
  if (d == null || d <= 0 || d >= 1e12) return '';
  final pounds = d.floor();
  final piasters = ((d - pounds) * 100).round();
  final out = StringBuffer('فقط ');
  if (pounds > 0) out.write('${numberInWords(pounds)} جنيهاً مصرياً');
  if (piasters > 0) {
    if (pounds > 0) out.write(' و');
    out.write('${numberInWords(piasters)} قرشاً');
  }
  out.write(' لا غير');
  return out.toString();
}
