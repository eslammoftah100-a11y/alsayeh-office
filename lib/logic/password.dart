/// 1.59: رفض كلمات المرور الشائعة عند وضع كلمة جديدة. من يدخل بكلمة قديمة يبقى داخلاً كما هو.
library;

const _common = {
  '123456', '1234567', '12345678', '123456789', '1234567890', '123123', '112233', '121212', '123321', '654321', '987654321',
  '102030', '010203', '112211', '159753', '147258', '147258369', '789456', '741852', '963852', '456789', '123654', '000000',
  'password', 'password1', 'passw0rd', 'qwerty', 'qwerty123', 'qwertyuiop', 'abc123', 'abcdef', 'iloveyou', 'admin', 'admin123',
  'welcome', 'letmein', 'monkey', 'dragon', 'egypt', 'egypt123', 'alsayeh', 'alsayeh123', 'elsayeh', 'sayeh123',
};

String _latin(String s) {
  const ar = '٠١٢٣٤٥٦٧٨٩';
  for (var i = 0; i < 10; i++) {
    s = s.replaceAll(ar[i], '$i');
  }
  return s.toLowerCase().trim();
}

bool _sequence(String s) {
  if (s.length < 4) return false;
  for (final step in const [1, -1]) {
    var ok = true;
    for (var i = 1; i < s.length && ok; i++) {
      ok = s.codeUnitAt(i) - s.codeUnitAt(i - 1) == step;
    }
    if (ok) return true;
  }
  return false;
}

/// سبب رفض كلمة المرور الجديدة، أو null إن كانت مقبولة.
/// [owner] كلمة المالك تفتح كل بيانات المكتب: 8 خانات فأكثر فيها حروف وأرقام.
String? weakPassword(String pw, {String phone = '', bool owner = false}) {
  if (pw.length < 6) return 'كلمة المرور 6 خانات على الأقل';
  final t = _latin(pw);
  final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.length >= 6 && (t.contains(digits) || (t.length >= 6 && digits.contains(t)))) return 'لا تجعل كلمة المرور من رقم التليفون';
  if (_common.contains(t) || t.split('').toSet().length < 3 || _sequence(t)) return 'كلمة المرور سهلة التخمين، اختر كلمة أصعب';
  if (owner && (pw.length < 8 || !RegExp(r'[0-9]').hasMatch(t) || !RegExp(r'[^0-9\s]').hasMatch(t))) return 'كلمة مرور المالك 8 خانات على الأقل، فيها حروف وأرقام';
  return null;
}
