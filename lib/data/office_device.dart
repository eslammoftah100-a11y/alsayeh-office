import '../logic/dates.dart';

/// 1.64: جهاز مفتوح على حساب عضو كما يعرضه الخادم. [key] رقم للعرض والخروج منه، لا معرّف الجهاز نفسه.
class OfficeDevice {
  const OfficeDevice({required this.key, this.name = '', this.type = '', required this.at, this.me = false});
  final String key, name, type;
  final DateTime at;

  /// هذا الجهاز.
  final bool me;

  /// [shift] فرق ساعة الجهاز عن الخادم.
  factory OfficeDevice.fromMap(Map<String, dynamic> m, int shift) => OfficeDevice(
    key: '${m['k']}',
    name: '${m['n'] ?? ''}',
    type: '${m['t'] ?? ''}',
    at: DateTime.fromMillisecondsSinceEpoch(((m['at'] as num?)?.toInt() ?? 0) + shift),
    me: m['me'] == true,
  );

  String get title => name.isEmpty ? 'جهاز بإصدار سابق' : name;
  String get icon => switch (type) { 'p' => 'desktop', 't' => 'tablet', _ => 'mobile' };
  String get kind => switch (type) { 'p' => 'كمبيوتر', 't' => 'تابلت', 'm' => 'موبايل', _ => 'لم يُحدَّث بعد' };

  /// الخادم يسجّل آخر اتصال كل بضع دقائق، فما قبلها بقليل لا يُكتب بالدقيقة.
  String get seen {
    if (me) return 'متصل الآن';
    if (DateTime.now().difference(at).inMinutes < 10) return 'آخر اتصال منذ قليل';
    if (dayOnly(at) == today()) return 'آخر اتصال ${hm(at)}';
    if (dayOnly(at) == addDays(today(), -1)) return 'آخر اتصال أمس';
    return 'آخر اتصال ${at.year == today().year ? dm(at) : dmy(at)}';
  }

  String get sub => '$kind · $seen';
}

String devicesCount(int n) => countAr(n, one: 'جهاز واحد', two: 'جهازان', few: 'أجهزة', many: 'جهازاً');
