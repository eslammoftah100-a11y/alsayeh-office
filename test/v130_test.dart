import 'dart:io';

import 'package:alsayeh_office/data/local_repository.dart';
import 'package:alsayeh_office/data/models.dart';
import 'package:alsayeh_office/forms/form_docx.dart';
import 'package:alsayeh_office/forms/forms.dart';
import 'package:alsayeh_office/logic/returns.dart';
import 'package:alsayeh_office/screens/search_screen.dart';
import 'package:alsayeh_office/state/app_state.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'forms_render_test.dart' show maxValues, sampleValues;

Future<void> _fonts() async {
  final l = FontLoader('IBMPlexSansArabic');
  for (final f in ['IBMPlexSansArabic-Regular.ttf', 'IBMPlexSansArabic-Bold.ttf']) {
    l.addFont(Future.value(ByteData.sublistView(File('assets/fonts/$f').readAsBytesSync())));
  }
  await l.load();
}

void main() {
  test('1.30: البحث الشامل يعرض أقسام النماذج والقرارات والأحكام والفحص بالعربي', () async {
    SharedPreferences.setMockInitialValues({
      'firstOpenDone': true,
      'sessionUserId': 'm1',
      'lastBackupAt': DateTime.now().toIso8601String(),
    });
    final s = AppState(
      repository: LocalRepository(rootOverride: Directory.systemTemp.createTempSync('alsayeh_v130')),
      demoMode: true,
    );
    await s.init();
    final fileId = s.files.first.id;
    for (final c in [kCatForm, kCatExam, kCatDecision, kCatRuling]) {
      s.forms.add(TaxForm(
        id: 'v130-$c',
        fileId: fileId,
        category: c,
        name: 'سجل البحث العربي $c',
        days: 30,
        noticeDate: DateTime(2026, 12, 1),
      ));
    }
    final groups = runGlobalSearch(s, 'سجل البحث العربي').map((h) => h.group).toSet();
    expect(groups, containsAll(['النماذج', 'نماذج الفحص', 'قرارات اللجان', 'أحكام المحاكم']));
    for (final g in groups) {
      expect(RegExp('[a-zA-Z]').hasMatch(g), isFalse, reason: g);
    }
    // الإقرارات بأسمائها لا بمفاتيحها الداخلية
    final f = s.files.firstWhere((x) => s.returnRecords.any((r) => r.fileId == x.id));
    final rets = runGlobalSearch(s, f.title).where((h) => h.group == 'الإقرارات').toList();
    expect(rets, isNotEmpty);
    for (final h in rets) {
      expect(RegExp('[a-zA-Z]').hasMatch(h.title), isFalse, reason: h.title);
    }
    // نفس اسم الإقرار في شاشة الإقرارات، والبحث بهذا الاسم يجده
    final due = generateReturns(f, s.calendar, DateTime(2020), DateTime(2030))
        .firstWhere((x) => s.returnRecords.any((r) => r.fileId == f.id && r.key == x.key));
    expect(returnTitle(due.key), due.title);
    expect(runGlobalSearch(s, due.title).any((h) => h.group == 'الإقرارات' && h.title == due.title), isTrue);
  });

  test('1.30: قيمة Word بنفس حجمها في PDF (لأقرب نصف نقطة) في كل القوالب', () async {
    await _fonts();
    final emblem = File('assets/images/eta_emblem.png').readAsBytesSync();
    var all = 0, exact = 0;
    for (final d in builtInForms()) {
      final limits = formInputLimits(d);
      for (final vals in [sampleValues(d), maxValues(d, limits)]) {
        final sizes = <Object, (double, double)>{};
        formDocx(d, vals, emblem, debugSizes: sizes);
        for (final (word, pdf) in sizes.values) {
          all++;
          final want = hp(pdf);
          if (word == want) exact++;
          // لا تصغير عن PDF إلا نصف نقطة (أصغر خطوة في Word) حيث خلية Word أضيق قليلاً
          expect(word, greaterThanOrEqualTo(want - 0.5), reason: '${d.id}: Word $word، PDF $pdf');
          expect(word, lessThanOrEqualTo(want), reason: '${d.id}: Word $word، PDF $pdf');
        }
      }
    }
    expect(all, greaterThan(200));
    expect(exact / all, greaterThan(0.9));
  });
}
