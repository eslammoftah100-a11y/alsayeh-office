import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// قناة الاتصال بوسيط المزامنة (Google Apps Script). تُستبدل في الاختبارات بخادم وهمي.
abstract class SyncTransport {
  /// يرسل طلباً ويعيد الرد، أو يرمي [SyncException].
  Future<Map<String, dynamic>> call(Map<String, dynamic> body);
}

class SyncException implements Exception {
  SyncException(this.code, [this.message = '']);

  /// offline | auth | locked | busy | server | gone | out (أُخرج الجهاز) | stopped (العضو موقوف)
  final String code;
  final String message;

  /// خطأ الخادم (error في رده) إلى كود يفهمه التطبيق.
  factory SyncException.fromServer(String e) {
    if (const {'busy', 'gone', 'out', 'stopped'}.contains(e)) return SyncException(e);
    if (e.contains('locked')) return SyncException('locked');
    if (e.contains('auth')) return SyncException('auth');
    return SyncException('server', e);
  }
  @override
  String toString() => 'SyncException($code) $message';
}

/// الاتصال الفعلي: POST نصي (بلا preflight)، ثم متابعة تحويل Apps Script (302) بطلب GET.
class HttpSyncTransport implements SyncTransport {
  HttpSyncTransport(this.url);
  final String url;

  @override
  Future<Map<String, dynamic>> call(Map<String, dynamic> body) async {
    // 1.58: السؤال الخفيف لا ينتظر طويلاً؛ يُعاد بعد ثوانٍ.
    // 1.64: وكلمة المرور في شاشة الدخول: اتصال ضعيف يُعامل كعدم اتصال.
    final limit = Duration(seconds: body['action'] == 'ping' ? 20 : (body['login'] == 1 && body['action'] == 'push' ? 30 : 90));
    try {
      var res = await http
          .post(
            Uri.parse(url),
            headers: {'Content-Type': 'text/plain;charset=utf-8'},
            body: jsonEncode(body),
          )
          .timeout(limit);
      var hops = 0;
      while ({301, 302, 303, 307, 308}.contains(res.statusCode) && hops < 5) {
        final loc = res.headers['location'];
        if (loc == null) break;
        res = await http
            .get(Uri.parse(loc))
            .timeout(limit);
        hops++;
      }
      if (res.statusCode != 200)
        throw SyncException('server', 'HTTP ${res.statusCode}');
      final j = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      if (j['ok'] != true) {
        throw SyncException.fromServer('${j['error'] ?? ''}');
      }
      return j;
    } on SyncException {
      rethrow;
    } on TimeoutException {
      throw SyncException('offline', 'timeout');
    } on FormatException catch (e) {
      throw SyncException('server', 'bad response: $e');
    } catch (e) {
      throw SyncException('offline', '$e');
    }
  }
}
