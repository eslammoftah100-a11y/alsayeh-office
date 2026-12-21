import 'dart:io';

import 'package:alsayeh_office/data/local_repository.dart';
import 'package:alsayeh_office/data/models.dart';
import 'package:alsayeh_office/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppState> _state() async {
  SharedPreferences.setMockInitialValues({
    'firstOpenDone': true,
    'sessionUserId': 'm1',
    'lastBackupAt': DateTime.now().toIso8601String(),
  });
  final s = AppState(
    repository: LocalRepository(
      rootOverride: Directory.systemTemp.createTempSync('alsayeh_v113'),
    ),
    demoMode: true,
  );
  await s.init();
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('نوع ضريبة في نموذج غير مسجل على الملف يُضاف للملف تلقائياً', () async {
    final s = await _state();
    final f = s.file('f7')!;
    expect(f.typeNames, ['قيمة مضافة']);
    await s.saveForm(
      TaxForm(
        id: 'x1',
        fileId: 'f7',
        name: 'نموذج 3 سداد',
        days: 30,
        taxType: ['دمغة', 'أرباح تجارية'].join(kTaxJoin),
        noticeDate: DateTime.now(),
        createdBy: 'm1',
      ),
    );
    expect(s.file('f7')!.typeNames, ['قيمة مضافة', 'دمغة', 'أرباح تجارية']);
    // نوع موجود لا يتكرر، والنوع الحر يُضاف كما هو.
    await s.saveForm(
      TaxForm(
        id: 'x2',
        fileId: 'f7',
        isDecision: true,
        name: 'قرار لجنة طعن',
        days: 60,
        taxType: ['قيمة مضافة', 'ضريبة الملاهي'].join(kTaxJoin),
        noticeDate: DateTime.now(),
        createdBy: 'm1',
      ),
    );
    expect(s.file('f7')!.typeNames, [
      'قيمة مضافة',
      'دمغة',
      'أرباح تجارية',
      'ضريبة الملاهي',
    ]);
    expect(
      s.logEntries.any((l) => l.action.contains('إضافة نوع ضريبة للملف')),
      isTrue,
    );
  });

  test(
    'بيانات الدعوى على قرار لجنة الطعن: تُحفظ وتظهر الجلسة في المواعيد',
    () async {
      final s = await _state();
      final f = s.forms.firstWhere((x) => x.id == 'fm2');
      expect(f.suitOnAppeal, isTrue);
      expect(s.forms.firstWhere((x) => x.id == 'fm1').suitOnAppeal, isFalse);
      final h = DateTime.now().add(const Duration(days: 20));
      f
        ..suitNo = '1234'
        ..suitYear = '79'
        ..suitCourt = 'محكمة القضاء الإداري'
        ..suitCircuit = 'السابعة ضرائب'
        ..suitFiled = DateTime.now()
        ..suitHearing = h
        ..suitNotes = 'أي ملاحظة'
        ..done = true;
      await s.saveForm(f);
      final back = TaxForm.fromMap(f.toMap());
      expect(back.suitNo, '1234');
      expect(back.suitCircuit, 'السابعة ضرائب');
      expect(back.suitHearing!.day, h.day);
      expect(back.suitNotes, 'أي ملاحظة');
      expect(s.upcomingHearings.map((x) => x.id), contains('fm2'));
      expect(
        s.upcoming().any(
          (u) =>
              u.formId == 'fm2' &&
              u.title.contains('جلسة الدعوى 1234 لسنة 79 ق'),
        ),
        isTrue,
      );
    },
  );

  test(
    '1.15: نموذج 1/8 خارج قائمة الأنواع، والمسجَّل منه سابقاً يبقى',
    () async {
      final s = await _state();
      expect(s.kinds.any((k) => k.name.contains('1/8')), isFalse);
      expect(s.kinds.any((k) => k.name == 'قرار لجنة طعن'), isTrue);
      await s.saveForm(
        TaxForm(
          id: 'old18',
          fileId: 'f1',
          name: 'نموذج 1/8 طعن',
          days: 60,
          noticeDate: DateTime.now(),
          createdBy: 'm1',
        ),
      );
      expect(s.forms.any((f) => f.id == 'old18'), isTrue);
    },
  );

  test(
    '1.17: الضريبة العقارية ليست نوعاً ثابتاً، والتصرفات العقارية باقية',
    () {
      expect(kTaxTypes.contains('الضريبة العقارية'), isFalse);
      expect(kTaxTypes.contains('تصرفات عقارية'), isTrue);
    },
  );
}
