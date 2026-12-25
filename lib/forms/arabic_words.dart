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

/// مبلغ بالحروف بلا «فقط» ولا «لا غير» (الموسوعة: الكلمتان مطبوعتان في الأصل حول الخانة)،
/// بتمييز العدد الصحيح: «خمسة جنيهات»، «أحد عشر جنيهاً»، «مائتا جنيه»، «ألف ومائتا جنيه وخمسون قرشاً».
String amountText(String v, {bool bare = false}) {
  const ar = '٠١٢٣٤٥٦٧٨٩';
  var t = v.trim();
  for (var i = 0; i < 10; i++) {
    t = t.replaceAll(ar[i], '$i');
  }
  t = t.replaceAll('٫', '.').replaceAll(RegExp(r'[^0-9.]'), '');
  final m = RegExp(r'^(\d*)(?:\.(\d*))?$').firstMatch(t);
  if (m == null) return '';
  // القروش من أول رقمين بعد العلامة، بلا كسور عائمة
  var pounds = int.tryParse(m[1]!.isEmpty ? '0' : m[1]!) ?? -1;
  final frac = '${m[2] ?? ''}000';
  var piasters = int.parse(frac.substring(0, 2)) + (int.parse(frac[2]) >= 5 ? 1 : 0);
  if (piasters == 100) {
    pounds++;
    piasters = 0;
  }
  if (pounds < 0 || pounds >= 1000000000000 || (pounds == 0 && piasters == 0)) return '';
  if (bare) {
    // «... جنيه مصري لا غير» مطبوعة بعد الخانة
    // مع القروش لا يلي العدد «جنيه» مباشرة، فيبقى تنوين التمييز ونون المثنى («خمسة وعشرون ألفاً و50/100»)
    final n = pounds == 0 ? 'صفر' : (pounds < 3 ? const ['واحد', 'اثنان'][pounds - 1] : _counted(pounds, '', '', '', '', '', joined: piasters == 0).trim());
    return piasters == 0 ? n : '$n و$piasters/100';
  }
  return [
    if (pounds > 0) _counted(pounds, 'جنيه واحد', 'جنيهان', 'جنيهات', 'جنيهاً', 'جنيه'),
    if (piasters > 0) _counted(piasters, 'قرش واحد', 'قرشان', 'قروش', 'قرشاً', 'قرش'),
  ].join(' و');
}

/// العدد مع معدوده: [one] للواحد، [two] للاثنين، [few] من 3 إلى 10، [acc] من 11 إلى 99، [gen] للمئات والألوف.
String _counted(int n, String one, String two, String few, String acc, String gen, {bool joined = true}) {
  if (n == 1) return one;
  if (n == 2) return two;
  final parts = <String>[];
  final groups = [
    (n ~/ 1000000000, 'مليار', 'ملياران', 'مليارا', 'مليارات', 'ملياراً'),
    ((n ~/ 1000000) % 1000, 'مليون', 'مليونان', 'مليونا', 'ملايين', 'مليوناً'),
    ((n ~/ 1000) % 1000, 'ألف', 'ألفان', 'ألفا', 'آلاف', 'ألفاً'),
  ];
  final r = n % 1000, last = groups.lastWhere((g) => g.$1 > 0, orElse: () => groups.first);
  for (final g in groups) {
    final (k, s1, s2, s2i, sf, sa) = g;
    if (k == 0) continue;
    // آخر جزء مضاف إلى المعدود مباشرة: تسقط نون المثنى وتنوين التمييز («ألفا جنيه»، «عشرون ألف جنيه»)
    final idafa = joined && r == 0 && identical(g, last);
    final u = k % 100;
    parts.add(switch (k) {
      1 => s1,
      2 => idafa ? s2i : s2,
      200 => 'مائتا $s1',
      _ when u >= 3 && u <= 10 => '${_under1000(k)} $sf',
      _ when u == 0 || u == 1 || u == 2 || idafa => '${_under1000(k)} $s1',
      _ => '${_under1000(k)} $sa',
    });
  }
  if (r > 0) parts.add(joined && r == 200 ? 'مائتا' : _under1000(r));
  final u = r % 100;
  final noun = r == 0 || u == 0 || u == 1 || u == 2 ? gen : (u <= 10 ? few : acc);
  return '${parts.join(' و')} $noun';
}
