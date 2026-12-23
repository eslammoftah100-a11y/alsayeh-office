import 'dart:io';
import 'dart:ui' as ui;

import 'package:alsayeh_office/forms/form_docx.dart';
import 'package:alsayeh_office/forms/form_paint.dart';
import 'package:alsayeh_office/forms/forms.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _fonts() async {
  final l = FontLoader('IBMPlexSansArabic');
  for (final f in [
    'IBMPlexSansArabic-Regular.ttf',
    'IBMPlexSansArabic-Bold.ttf',
  ]) {
    l.addFont(
      Future.value(ByteData.sublistView(File('assets/fonts/$f').readAsBytesSync())),
    );
  }
  await l.load();
}

Future<FormStyle> testStyle() async {
  final codec = await ui.instantiateImageCodec(
    File('assets/images/eta_emblem.png').readAsBytesSync(),
  );
  return FormStyle(emblem: (await codec.getNextFrame()).image);
}

void main() {
  test('render all forms (blank and sample) for review', () async {
    await _fonts();
    final style = await testStyle();
    final dir = Directory('build/forms')..createSync(recursive: true);
    const custom = CustomFormSpec(
      id: 'custom-sample',
      title: 'طلب الاطلاع على الملف الضريبي',
      addressee: 'السيد الأستاذ / رئيس مأمورية',
      body: 'برجاء التكرم بالموافقة على الاطلاع على الملف الضريبي للممول الموضح بياناته بعد.',
      fields: ['اسم الممول', 'رقم التسجيل الضريبي', 'سبب الاطلاع'],
      closing: 'وتفضلوا بقبول فائق الاحترام ،،،',
    );
    for (final d in [...builtInForms(), customForm(custom)]) {
      for (final (tag, vals) in [('blank', <String, dynamic>{}), ('filled', sampleValues(d))]) {
        final imgs = await renderForm(d, vals, style, k: 2);
        File('${dir.path}/${d.id}-$tag.docx').writeAsBytesSync(
          formDocx(d, vals, File('assets/images/eta_emblem.png').readAsBytesSync()),
        );
        for (var i = 0; i < imgs.length; i++) {
          File('${dir.path}/${d.id}-$tag-p${i + 1}.png')
              .writeAsBytesSync(await pngOf(imgs[i]));
        }
      }
    }
  });
}

/// بيانات توضيحية وهمية لكل خانة.
Map<String, dynamic> sampleValues(FormDef d) {
  final v = <String, dynamic>{};
  for (final i in d.inputs) {
    v[i.key] = switch (i.kind) {
      FKind.regNo => '123456789',
      FKind.date => '2026/12/23',
      FKind.amount => '125000',
      FKind.number => '12',
      FKind.choice => i.options.isEmpty ? 'نعم' : i.options.first,
      FKind.multi => i.options.take(2).toList(),
      FKind.long => 'نص توضيحي وهمي لهذه الخانة يمتد على أكثر من سطر لاختبار الالتفاف داخل المساحة المخصصة.',
      _ => switch (i.src) {
        FSrc.office => 'ضرائب المنشية',
        FSrc.taxpayer => 'شركة النموذج التوضيحي للتجارة',
        FSrc.signerName => 'إسلام السايح',
        FSrc.signerRole => 'وكيلاً عن الممول',
        FSrc.phone => '01000000000',
        FSrc.email => 'demo@example.com',
        _ => 'بيان توضيحي',
      },
    };
  }
  return v;
}
