/// 1.59: شاشات التعديل المفتوحة الآن. المزامنة كل ثوانٍ قد تُبدّل السجل على الجهاز وشاشته مفتوحة بقيمه القديمة؛
/// فنعرف بها أن أساس التعديل هو السجل كما كان عند فتح الشاشة، لا ما وصل بعدها.
class EditWatch {
  static int _open = 0;
  static DateTime _since = DateTime(0), _ended = DateTime(0);

  static void begin() {
    if (_open++ == 0 && DateTime.now().difference(_ended).inSeconds >= 5) _since = DateTime.now();
  }

  static void end() {
    if (_open > 0 && --_open == 0) _ended = DateTime.now();
  }

  static Future<T> during<T>(Future<T> f) {
    begin();
    return f.whenComplete(end);
  }

  /// هل سجل استُبدل وقت [at] قد تكون شاشة مفتوحة (أو أُغلقت للتو للحفظ) ما زالت على نسخته السابقة؟
  /// والثانيتان لما يلي السحب مباشرة قبل أن تتحدث الشاشات.
  static bool covers(DateTime at) {
    final now = DateTime.now();
    if (now.difference(at).inMilliseconds < 2000) return true;
    return !at.isBefore(_since) && (_open > 0 || now.difference(_ended).inSeconds < 5);
  }
}
