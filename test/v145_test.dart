// 1.45: شعار المكتب أعلى الصفحة الأولى من قوالب الطلبات، بالمواضع المعتمدة (logo-on-templates).
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:alsayeh_office/forms/form_paint.dart' show kA4W;
import 'package:alsayeh_office/forms/forms.dart';
import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'forms_render_test.dart' show sampleValues, maxValues;

Future<void> _fonts() async {
  final l = FontLoader('IBMPlexSansArabic');
  for (final f in ['IBMPlexSansArabic-Regular.ttf', 'IBMPlexSansArabic-Bold.ttf']) {
    l.addFont(Future.value(ByteData.sublistView(File('assets/fonts/$f').readAsBytesSync())));
  }
  await l.load();
}

Future<ui.Image> _img(String p) async => (await (await ui.instantiateImageCodec(File(p).readAsBytesSync())).getNextFrame()).image;

const _custom = CustomFormSpec(
  id: 'custom-sample',
  title: 'طلب الاطلاع على الملف الضريبي',
  addressee: 'السيد الأستاذ / رئيس مأمورية',
  body: 'برجاء التكرم بالموافقة على الاطلاع على الملف الضريبي للممول الموضح بياناته بعد.',
  fields: ['اسم الممول', 'رقم التسجيل الضريبي', 'سبب الاطلاع'],
  closing: 'وتفضلوا بقبول فائق الاحترام ،،،',
);

void main() {
  test('every template has its approved spot, and the logo fits the page', () {
    for (final d in builtInForms()) {
      expect(kOfficeLogoBoxes.containsKey(d.id), isTrue, reason: d.id);
    }
    expect(officeLogoBox('custom-anything'), kOfficeLogoTopCenter);
    for (final b in kOfficeLogoBoxes.values) {
      expect(b.x, greaterThan(10));
      expect(b.y, greaterThan(5));
      expect(b.x + b.w, lessThan(kA4W - 10));
    }
    // أعلى المنتصف فعلاً في الرأس المعتاد
    expect((kOfficeLogoTopCenter.x + kOfficeLogoTopCenter.w / 2 - kA4W / 2).abs(), lessThan(1));
    expect((kOfficeLogoBoxes['eta-advance-4-withdrawal']!.x + kOfficeLogoBoxes['eta-advance-4-withdrawal']!.w / 2 - kA4W / 2).abs(), lessThan(1));
  });

  test('the logo touches no ink, blank or filled to the limit, and changes nothing else', () async {
    await _fonts();
    final emblem = await _img('assets/images/eta_emblem.png');
    final logo = await _img('assets/images/office_logo.png');
    final plain = FormStyle(emblem: emblem);
    final withLogo = plain.withLogo(logo);
    const k = 2.0;
    for (final d in [...builtInForms(), customForm(_custom)]) {
      final limits = formInputLimits(d);
      for (final vals in [<String, dynamic>{}, sampleValues(d), maxValues(d, limits)]) {
        final a = await renderForm(d, vals, plain, k: k);
        final b = await renderForm(d, vals, withLogo, k: k);
        expect(b.length, a.length, reason: d.id);
        final pa = (await a[0].toByteData())!.buffer.asUint8List();
        final pb = (await b[0].toByteData())!.buffer.asUint8List();
        final w = a[0].width, h = a[0].height;
        final box = officeLogoBox(d.id);
        const pad = 4.0; // نقاط حول الشعار بلا حبر
        final x0 = ((box.x - pad) * k).floor(), x1 = ((box.x + box.w + pad) * k).ceil();
        final y0 = ((box.y - pad) * k).floor(), y1 = ((box.y + box.h + pad) * k).ceil();
        var inkInside = 0, changedOutside = 0, drawn = 0;
        for (var y = 0; y < h; y++) {
          for (var x = 0; x < w; x++) {
            final i = (y * w + x) * 4;
            final inside = x >= x0 && x < x1 && y >= y0 && y < y1;
            if (inside) {
              final lum = (pa[i] + pa[i + 1] + pa[i + 2]) / 3;
              if (lum < 235) inkInside++;
              if (pa[i] != pb[i] || pa[i + 1] != pb[i + 1] || pa[i + 2] != pb[i + 2]) drawn++;
            } else if (pa[i] != pb[i] || pa[i + 1] != pb[i + 1] || pa[i + 2] != pb[i + 2]) {
              changedOutside++;
            }
          }
        }
        expect(inkInside, 0, reason: '${d.id}: the logo spot must be empty');
        expect(changedOutside, 0, reason: '${d.id}: nothing outside the logo changes');
        expect(drawn, greaterThan(500), reason: '${d.id}: the logo is drawn');
        for (var i = 1; i < a.length; i++) {
          final qa = (await a[i].toByteData())!.buffer.asUint8List(), qb = (await b[i].toByteData())!.buffer.asUint8List();
          expect(qa, qb, reason: '${d.id}: later pages stay without the logo');
        }
        for (final im in [...a, ...b]) {
          im.dispose();
        }
      }
    }
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('Word: the logo floats at the same spot and only when asked', () {
    final emblemPng = File('assets/images/eta_emblem_docx.png').readAsBytesSync();
    final logoPng = File('assets/images/office_logo_docx.png').readAsBytesSync();
    for (final d in [...builtInForms(), customForm(_custom)]) {
      final v = sampleValues(d);
      final plain = ZipDecoder().decodeBytes(formDocx(d, v, emblemPng));
      final logo = ZipDecoder().decodeBytes(formDocx(d, v, emblemPng, officeLogoPng: logoPng));
      String doc(Archive a) => utf8.decode(a.findFile('word/document.xml')!.content as List<int>);
      expect(plain.findFile('word/media/office_logo.png'), isNull);
      expect(doc(plain).contains('rIdOfficeLogo'), isFalse);
      expect(logo.findFile('word/media/office_logo.png'), isNotNull, reason: d.id);
      final x = doc(logo);
      expect('rIdOfficeLogo'.allMatches(x).length, 1, reason: d.id);
      final b = officeLogoBox(d.id);
      expect(x.contains('<wp:positionH relativeFrom="page"><wp:posOffset>${(b.x * 12700).round()}</wp:posOffset>'), isTrue, reason: d.id);
      expect(x.contains('<wp:positionV relativeFrom="page"><wp:posOffset>${(b.y * 12700).round()}</wp:posOffset>'), isTrue, reason: d.id);
      // الشعار طافٍ في فقرة خارج الجداول (Word يثبّت صورة الخلية داخلها)، وباقي الملف كما هو حرفاً بحرف
      final run = RegExp(r'<w:r><w:drawing><wp:anchor[^]*?name="office_logo\.png"[^]*?</w:drawing></w:r>').firstMatch(x)!;
      final before = x.substring(x.indexOf('<w:body>'), run.start);
      expect('<w:tbl>'.allMatches(before).length, '</w:tbl>'.allMatches(before).length, reason: '${d.id}: not inside a table');
      var same = x.replaceRange(run.start, run.end, '');
      const thin = '<w:p><w:pPr><w:spacing w:before="0" w:after="0" w:line="12" w:lineRule="exact"/><w:rPr><w:sz w:val="2"/></w:rPr></w:pPr></w:p>';
      if (same.contains('<w:body>$thin')) same = same.replaceFirst('<w:body>$thin', '<w:body>');
      String norm(String s) => s.replaceAll(RegExp(r' id="\d+"| name="\w+\d+"'), '');
      expect(norm(same), norm(doc(plain)), reason: d.id);
      expect(utf8.decode(logo.findFile('word/_rels/document.xml.rels')!.content as List<int>).contains('media/office_logo.png'), isTrue);
    }
  });

  test('the Word logo stays small', () {
    expect(File('assets/images/office_logo_docx.png').lengthSync(), lessThan(40000));
  });
}

