// 1.24: قواعد خانات القوالب (القيود والحدود) وملف Word بجداول عادية.
import 'dart:convert';
import 'dart:io';

import 'package:alsayeh_office/forms/forms.dart';
import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _fonts() async {
  final l = FontLoader('IBMPlexSansArabic');
  for (final f in ['IBMPlexSansArabic-Regular.ttf', 'IBMPlexSansArabic-Bold.ttf']) {
    l.addFont(Future.value(ByteData.sublistView(File('assets/fonts/$f').readAsBytesSync())));
  }
  await l.load();
}

FInput _in(FormDef d, String key) => d.inputs.firstWhere((i) => i.key == key);

String _docXml(List<int> docx) {
  final a = ZipDecoder().decodeBytes(docx);
  return utf8.decode(a.findFile('word/document.xml')!.content as List<int>);
}

void main() {
  setUpAll(_fonts);

  test('numeric limits: reg no 9, national id 14, phone 11, poa number accepts text', () {
    for (final d in builtInForms()) {
      final lim = formInputLimits(d);
      for (final i in d.inputs) {
        final r = inputRule(i);
        if (i.kind == FKind.regNo || i.key == 'regNo') {
          expect(r.digits, isTrue, reason: '${d.id}/${i.key}');
          expect(lim[i.key], 9, reason: '${d.id}/${i.key}');
        }
        if (i.key == 'nationalId' || i.key.endsWith('_nid')) {
          expect(r.digits, isTrue, reason: '${d.id}/${i.key}');
          expect(lim[i.key], 14, reason: '${d.id}/${i.key}');
        }
        if (i.key == 'phone' || i.key.endsWith('_phone')) expect(lim[i.key], 11, reason: '${d.id}/${i.key}');
        if (i.key == 'poaNo' || i.key == 'poa') expect(r.digits, isFalse, reason: '${d.id}/${i.key}');
        if (i.kind == FKind.amount || i.kind == FKind.number) expect(r.digits, isTrue, reason: '${d.id}/${i.key}');
      }
    }
  });

  test('every free text field has a space-based limit', () {
    for (final d in builtInForms()) {
      final lim = formInputLimits(d);
      for (final i in d.inputs) {
        if (i.kind == FKind.text && !i.key.contains('_')) {
          expect(lim[i.key], isNotNull, reason: '${d.id}/${i.key}');
          expect(lim[i.key], greaterThanOrEqualTo(3), reason: '${d.id}/${i.key}');
        }
      }
    }
  });

  test('fiscal year: day/month only, end is the day before the start', () {
    final d = builtInForms().firstWhere((x) => x.id == 'eta-2-registration-legal-entities');
    expect(_in(d, 'fyStart').kind, FKind.dayMonth);
    expect(fyEndOf(1, 1), '31/12');
    expect(fyEndOf(1, 7), '30/6');
    expect(fyEndOf(1, 3), '28/2');
  });

  test('Word: plain tables and paragraphs, no floating text boxes, form font embedded', () {
    final emblem = File('assets/images/eta_emblem.png').readAsBytesSync();
    final reg = File('assets/fonts/IBMPlexSansArabic-Regular.ttf').readAsBytesSync();
    for (final d in builtInForms()) {
      final bytes = formDocx(d, {}, emblem, fontRegular: reg);
      final a = ZipDecoder().decodeBytes(bytes);
      final xml = _docXml(bytes);
      expect(xml, isNot(contains('txbx')), reason: d.id);
      expect(xml, isNot(contains('AlternateContent')), reason: d.id);
      // نماذج الموسوعة: الأشكال المستديرة (خاتم، إطار بأركان مدورة) صورة خلف الكلام لا مربع نص؛ قوالب السايح بلا أي صورة عائمة
      if (!d.dense) expect(xml, isNot(contains('wp:anchor')), reason: d.id);
      for (final m in RegExp(r'<wp:anchor [^>]*>').allMatches(xml)) {
        expect(m[0], contains('behindDoc="1"'), reason: d.id);
      }
      expect(xml, contains('<w:tbl>'), reason: d.id);
      // الشعار داخل السطر (نماذج الموسوعة بلا شعار في أصلها، مثل رد الضريبة، بلا صورة)
      if (d.pages.expand((p) => p).any((e) => e is FEmblem)) expect(xml, contains('wp:inline'), reason: d.id);
      expect(a.findFile('word/fonts/font1.odttf'), isNotNull, reason: d.id);
      // كل جدول يتبعه فقرة أو نهاية خلية/صف (لا جدولان متلاصقان يدمجهما Word)
      expect(xml, isNot(contains('</w:tbl><w:tbl>')), reason: d.id);
    }
  });

  test('Word: values are black, empty placeholders and the word «branch» are not printed', () {
    final emblem = File('assets/images/eta_emblem.png').readAsBytesSync();
    final d = builtInForms().firstWhere((x) => x.id == 'eta-4-registration-replacement');
    final xml = _docXml(formDocx(d, {'address': '[العنوان]'}, emblem));
    expect(xml, isNot(contains('[العنوان]')));
    expect(xml, isNot(contains('كود الفرع')));
    final colors = RegExp(r'w:color w:val="(\w+)"').allMatches(xml).map((m) => m[1]).toSet();
    expect(colors, {'000000'});
    final withBranch = _docXml(formDocx(d, {'branchCode': '12'}, emblem));
    expect(withBranch, contains('كود الفرع'));
  });
}
