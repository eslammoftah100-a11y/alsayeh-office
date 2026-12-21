import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

/// زر التحديث مثل التطبيقات السابقة: latest.json في المستودع يحدد آخر نسخة ورابطها.
class UpdateInfo {
  UpdateInfo({
    required this.version,
    required this.build,
    required this.url,
    required this.notes,
  });
  final String version;
  final int build;
  final String url;
  final List<String> notes;
}

const kFallbackVersion = '1.13.0';
const kFallbackBuild = 13;

class UpdateService {
  static const latestUrl =
      'https://raw.githubusercontent.com/eslammoftah100-a11y/alsayeh-office/main/latest.json';

  static Future<({String version, int build})> current() async {
    try {
      final i = await PackageInfo.fromPlatform();
      return (version: i.version, build: int.tryParse(i.buildNumber) ?? 0);
    } catch (_) {
      return (version: kFallbackVersion, build: kFallbackBuild);
    }
  }

  /// يرجع معلومات النسخة الأحدث لو موجودة، أو null لو التطبيق محدّث. يرمي خطأ لو تعذّر الاتصال.
  static Future<UpdateInfo?> check() async {
    final r = await http
        .get(Uri.parse(latestUrl))
        .timeout(const Duration(seconds: 12));
    if (r.statusCode != 200) throw Exception('http ${r.statusCode}');
    final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    final info = UpdateInfo(
      version: '${j['version']}',
      build: (j['build'] as num).toInt(),
      url: '${j['url']}',
      notes: (j['notes'] as List? ?? []).map((e) => '$e').toList(),
    );
    final cur = await current();
    return info.build > cur.build ? info : null;
  }

  /// تنزيل ملف التحديث داخل التطبيق (في مجلده الخاص، بلا صلاحيات تخزين)، مع نسبة التقدم من 0 إلى 1.
  static Future<File> download(
    UpdateInfo info,
    void Function(int received, int total) onProgress,
  ) async {
    final dir = Directory('${(await getTemporaryDirectory()).path}/updates')
      ..createSync(recursive: true);
    for (final old in dir.listSync()) {
      try {
        old.deleteSync();
      } catch (_) {}
    }
    final file = File('${dir.path}/alsayeh-${info.build}.apk');
    final client = http.Client();
    try {
      final res = await client
          .send(http.Request('GET', Uri.parse(info.url)))
          .timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) throw Exception('http ${res.statusCode}');
      final total = res.contentLength ?? 0;
      var got = 0;
      final sink = file.openWrite();
      await for (final chunk in res.stream) {
        sink.add(chunk);
        got += chunk.length;
        onProgress(got, total);
      }
      await sink.close();
      if (total > 0 && got < total) throw Exception('incomplete');
      return file;
    } finally {
      client.close();
    }
  }

  /// يفتح شاشة تثبيت أندرويد للملف المنزَّل. أندرويد يطلب تأكيد «تثبيت» دائماً، ويطلب أول مرة السماح للتطبيق بالتثبيت.
  static Future<bool> install(File apk) async {
    final r = await OpenFilex.open(
      apk.path,
      type: 'application/vnd.android.package-archive',
    );
    return r.type == ResultType.done;
  }

  /// التحقق التلقائي مرة واحدة عند فتح التطبيق.
  static bool autoChecked = false;
}

/// يعرض الإصدار بلا «.0» الأخيرة: 1.8.0 ← 1.8
String shortVersion(String v) =>
    v.endsWith('.0') ? v.substring(0, v.length - 2) : v;
