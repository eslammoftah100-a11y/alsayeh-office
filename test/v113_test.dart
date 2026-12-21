import 'dart:io';

import 'package:alsayeh_office/data/local_repository.dart';
import 'package:alsayeh_office/data/models.dart';
import 'package:alsayeh_office/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppState> _state() async {
  SharedPreferences.setMockInitialValues({'firstOpenDone': true, 'sessionUserId': 'm1', 'lastBackupAt': DateTime.now().toIso8601String()});
  final s = AppState(repository: LocalRepository(rootOverride: Directory.systemTemp.createTempSync('alsayeh_v113')), demoMode: true);
  await s.init();
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('نوع ضريبة في نموذج غير مسجل على الملف يُضاف للملف تلقائياً', () async {
    final s = await _state();
    final f = s.file('f7')!;
    expect(f.typeNames, ['قيمة مضافة']);
    await s.saveForm(TaxForm(id: 'x1', fileId: 'f7', name: 'نموذج 3 سداد', days: 30, taxType: ['دمغة', 'أرباح تجارية'].join(kTaxJoin), noticeDate: DateTime.now(), createdBy: 'm1'));
    expect(s.file('f7')!.typeNames, ['قيمة مضافة', 'دمغة', 'أرباح تجارية']);
    // نوع موجود لا يتكرر، والنوع الحر يُضاف كما هو.
    await s.saveForm(TaxForm(id: 'x2', fileId: 'f7', isDecision: true, name: 'قرار لجنة طعن', days: 60, taxType: ['قيمة مضافة', 'ضريبة الملاهي'].join(kTaxJoin), noticeDate: DateTime.now(), createdBy: 'm1'));
    expect(s.file('f7')!.typeNames, ['قيمة مضافة', 'دمغة', 'أرباح تجارية', 'ضريبة الملاهي']);
    expect(s.logEntries.any((l) => l.action.contains('إضافة نوع ضريبة للملف')), isTrue);
  });
}
