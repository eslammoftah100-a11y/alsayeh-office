import 'dart:convert';
import 'dart:io';

import 'package:alsayeh_office/forms/forms.dart';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';

String _docXml(List<int> docx) {
  final a = ZipDecoder().decodeBytes(docx);
  return utf8.decode(a.findFile('word/document.xml')!.content as List<int>);
}

/// عدد سطور النقط في ملف Word (فقرة نصها نقط متصلة).
int _dotLines(String xml) => RegExp(r'<w:t[^>]*>\.{12,}').allMatches(xml).length;

void main() {
  test('1.28: خانة Word الفارغة على عدة سطور نقط تُطبع بكل سطورها كالـPDF', () {
    final emblem = File('assets/images/eta_emblem.png').readAsBytesSync();
    for (final (id, key, n) in [
      ('eta-25-cessation', 'partial', 7),
      ('eta-25-cessation', 'reason', 5),
      ('eta-4-registration-replacement', 'reasons', 3),
    ]) {
      final d = builtInForms().firstWhere((x) => x.id == id);
      final blank = _dotLines(_docXml(formDocx(d, {}, emblem)));
      // كلمة واحدة تشغل السطر الأول، والباقي نقط: الفارغ يزيد سطراً واحداً بالضبط
      final one = _dotLines(_docXml(formDocx(d, {key: 'كلمة'}, emblem)));
      expect(blank - one, 1, reason: '$id/$key: الفارغ لازم يطبع $n سطور');
    }
  });
}
