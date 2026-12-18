import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

/// زر التحديث مثل التطبيقات السابقة: latest.json في المستودع يحدد آخر نسخة ورابطها.
class UpdateInfo {
  UpdateInfo({required this.version, required this.build, required this.url, required this.notes});
  final String version;
  final int build;
  final String url;
  final List<String> notes;
}

const kFallbackVersion = '0.1.2';
const kFallbackBuild = 3;

class UpdateService {
  static const latestUrl = 'https://raw.githubusercontent.com/eslammoftah100-a11y/alsayeh-office/main/latest.json';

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
    final r = await http.get(Uri.parse(latestUrl)).timeout(const Duration(seconds: 12));
    if (r.statusCode != 200) throw Exception('http ${r.statusCode}');
    final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    final info = UpdateInfo(version: '${j['version']}', build: (j['build'] as num).toInt(), url: '${j['url']}', notes: (j['notes'] as List? ?? []).map((e) => '$e').toList());
    final cur = await current();
    return info.build > cur.build ? info : null;
  }
}
