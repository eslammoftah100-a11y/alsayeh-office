import 'dart:io';
import 'dart:ui' as ui;

import 'package:alsayeh_office/forms/forms.dart';

import 'forms_render_test.dart' show sampleValues;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<FormStyle> _style() async {
  final l = FontLoader('IBMPlexSansArabic');
  for (final f in ['IBMPlexSansArabic-Regular.ttf', 'IBMPlexSansArabic-Bold.ttf']) {
    l.addFont(Future.value(ByteData.sublistView(File('assets/fonts/$f').readAsBytesSync())));
  }
  await l.load();
  final codec = await ui.instantiateImageCodec(File('assets/images/eta_emblem.png').readAsBytesSync());
  return FormStyle(emblem: (await codec.getNextFrame()).image);
}

void main() {
  test('1.26: الرسم المحمي لا يقبل إلا رسمتين متطابقتين، ويتجاوز الرسم الناقص', () async {
    final style = await _style();
    final d = builtInForms().firstWhere((x) => x.id.contains('dispute'));
    final good = sampleValues(d);
    // رسم ثابت: إحماء + رسمتان متطابقتان
    final ok = await renderFormChecked(d, good, style, k: 1);
    expect(lastFormRenderTries, 3);
    expect(ok.repaired, isFalse);
    final ref = [for (final x in ok.rgba) formPixelPrint(x)];
    ok.dispose();
    // أول رسمتين ناقصتين (محاكاة: نص مختلف)، ثم سليم: الناتج هو السليم
    final bad = {...good, 'taxpayer': ''};
    final fixed = await renderFormChecked(d, good, style, k: 1,
        draw: (int i) => renderForm(d, i < 2 ? bad : good, style, k: 1));
    expect([for (final x in fixed.rgba) formPixelPrint(x)], ref);
    expect(fixed.repaired, isTrue);
    fixed.dispose();
    // رسم لا يستقر أبداً: خطأ بدل حفظ صفحة مشكوك فيها
    expect(
      renderFormChecked(d, good, style, k: 1, maxTries: 3,
          draw: (int i) => renderForm(d, {...good, 'taxpayer': 'ن${i + 1}'}, style, k: 1)),
      throwsA(isA<FormRenderException>()),
    );
    // PDF من الصفحات نفسها
    final pages = await renderFormChecked(d, good, style, k: 1);
    final pdf = await formPdfFromPages(pages, 'تجربة');
    expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
    pages.dispose();
  });
}
