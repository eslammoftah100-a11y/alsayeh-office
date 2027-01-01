import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../logic/dates.dart';

const _app = MethodChannel('alsayeh/app');

/// 1.21: «أضف لتقويمي»: يفتح شاشة موعد جديد في تقويم الموبايل مملوءة بالعنوان والتاريخ والتفاصيل،
/// والمستخدم يضغط «حفظ» في التقويم بنفسه. لو لم يوجد تطبيق تقويم يُفتح تقويم جوجل على الويب.
Future<bool> addToCalendar({
  required String title,
  required DateTime day,
  String details = '',
}) async {
  final d = DateTime(day.year, day.month, day.day);
  final begin = DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch;
  final end = DateTime.utc(d.year, d.month, d.day + 1).millisecondsSinceEpoch;
  try {
    final ok = await _app.invokeMethod<bool>('addToCalendar', {
      'title': title,
      'details': details,
      'begin': begin,
      'end': end,
      'allDay': true,
    });
    if (ok == true) return true;
  } catch (_) {}
  String ymd(DateTime x) =>
      '${x.year}${'${x.month}'.padLeft(2, '0')}${'${x.day}'.padLeft(2, '0')}';
  final uri = Uri.https('calendar.google.com', '/calendar/render', {
    'action': 'TEMPLATE',
    'text': title,
    'dates': '${ymd(d)}/${ymd(addDays(d, 1))}',
    'details': details,
  });
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}
