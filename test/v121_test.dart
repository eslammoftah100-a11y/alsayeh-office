import 'dart:io';

import 'package:alsayeh_office/data/local_repository.dart';
import 'package:alsayeh_office/data/models.dart';
import 'package:alsayeh_office/data/permissions.dart';
import 'package:alsayeh_office/data/repository.dart';
import 'package:alsayeh_office/logic/dates.dart';
import 'package:alsayeh_office/services/export_service.dart';
import 'package:alsayeh_office/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppState> _state([String user = 'm1']) async {
  SharedPreferences.setMockInitialValues({
    'firstOpenDone': true,
    'sessionUserId': user,
    'lastBackupAt': DateTime.now().toIso8601String(),
  });
  final s = AppState(
    repository: LocalRepository(
      rootOverride: Directory.systemTemp.createTempSync('alsayeh_v121'),
    ),
    demoMode: true,
  );
  await s.init();
  return s;
}

/// ربط بأثر 500,000 على ملف f1 ثم قرار لجنة بأثر 320,000 لنفس الفترة والنوع.
Future<void> addSaving(AppState s) async {
  final b = s.forms.firstWhere((x) => x.id == 'fm1');
  b.impact = '500,000';
  await s.saveForm(b);
  await s.saveForm(
    TaxForm(
      id: 'dx1',
      fileId: 'f1',
      category: kCatDecision,
      name: 'قرار لجنة داخلية',
      days: 0,
      taxType: 'أرباح تجارية',
      noticeDate: today().subtract(const Duration(days: 5)),
      issueDate: today().subtract(const Duration(days: 6)),
      periodFrom: b.periodFrom,
      periodTo: b.periodTo,
      impact: '320000',
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'ما وفّره المكتب: الأصلي من نموذج الربط والنهائي من آخر قرار أو حكم',
    () async {
      final s = await _state();
      expect(s.savingsOfFiles(s.visibleFiles), isEmpty);
      await addSaving(s);
      var rows = s.savingsOfClient('c1');
      expect(rows.length, 1);
      expect(rows.first.original, 500000);
      expect(rows.first.finalAmount, 320000);
      expect(s.savingsTotal(rows), 180000);
      // حكم أحدث لنفس الفترة والنوع يصبح هو النهائي.
      await s.saveForm(
        TaxForm(
          id: 'rx1',
          fileId: 'f1',
          category: kCatRuling,
          name: 'حكم أول درجة',
          days: 60,
          taxType: 'أرباح تجارية',
          noticeDate: today(),
          issueDate: today(),
          periodFrom: s.forms.firstWhere((x) => x.id == 'fm1').periodFrom,
          periodTo: s.forms.firstWhere((x) => x.id == 'fm1').periodTo,
          impact: '250000',
        ),
      );
      rows = s.savingsOfClient('c1');
      expect(rows.first.last.id, 'rx1');
      expect(s.savingsTotal(rows), 250000);
      // فترة مختلفة لا تُحسب.
      expect(s.savingsOfClient('c2'), isEmpty);
      expect(egp(180000), '180,000 جنيه');
      expect(money('١٢٬٥٠٠'), 12500); // أرقام عربية وفاصل آلاف عربي
      expect(money('12,500.5'), 12500.5);
    },
  );

  test(
    'تقرير الموقف الضريبي يستبعد الملف السري، واستخراجه صلاحية جديدة',
    () async {
      final s = await _state();
      expect(kAllPerms.contains('export.clientReport'), isTrue);
      expect(kLegacyStaffPerms.contains('export.clientReport'), isFalse);
      expect(
        kDefaultJobTemplates['محامٍ']!.contains('export.clientReport'),
        isFalse,
      );
      final f1 = s.file('f1')!;
      var r = clientPositionReport(s, s.client('c1')!);
      expect(r.rows.any((x) => x[0] == 'ملف ${f1.codeLabel}'), isTrue);
      f1.confidential = true;
      r = clientPositionReport(s, s.client('c1')!);
      expect(r.rows.any((x) => x[0] == 'ملف ${f1.codeLabel}'), isFalse);
    },
  );

  test('سجل التواصل: يُسجَّل بتاريخه وفاعله، والملاحظة لصاحبه', () async {
    final s = await _state('m3');
    final x = await s.logContact('c1', 'call', '01000001001');
    expect(x, isNotNull);
    expect(s.contactsOf('c1').first.memberId, 'm3');
    await s.setContactNote(x!, 'لم يرد');
    expect(s.contactsOf('c1').first.note, 'لم يرد');
    final all = await s.repo.loadAll();
    expect(all[Col.contacts]!.length, 1);
  });

  test(
    'الحجز والتحصيل: للمالك والمدير افتراضياً، والتقسيط والتنبيهات',
    () async {
      expect(
        kLegacyStaffPerms.any((k) => k.startsWith('collection.')),
        isFalse,
      );
      final s = await _state();
      final d = DebtCase(
        id: 'd1',
        fileId: 'f1',
        amount: '120000',
        taxType: 'قيمة مضافة',
      );
      await s.saveDebt(d);
      final first = DateTime(2027, 1, 31);
      d.installments = AppState.splitInstallments(120000, 3, first);
      expect(d.installments.map((i) => i.amount), ['40000', '40000', '40000']);
      expect(d.installments[1].due, DateTime(2027, 2, 28)); // آخر يوم في فبراير
      expect(d.installments[2].due, DateTime(2027, 3, 31));
      final odd = AppState.splitInstallments(100, 3, first);
      expect(
        odd.fold<double>(0, (a, i) => a + money(i.amount)!),
        closeTo(100, 0.001),
      );
      await s.saveDebt(d);
      await s.setInstallmentPaid(d, d.installments.first, true);
      expect(d.unpaid.length, 2);
      // عضو بلا صلاحية لا يرى المديونيات.
      final s3 = await _state('m3');
      expect(s3.can('collection.view'), isFalse);
      expect(s3.visibleDebts, isEmpty);
    },
  );

  test('قسط مستحق بعد 3 أيام يُرسل تنبيهاً لمن يرى التحصيل', () async {
    final s = await _state();
    final d = DebtCase(id: 'd2', fileId: 'f1', amount: '9000');
    d.installments = [
      Installment(
        id: 'i1',
        due: today().add(const Duration(days: 3)),
        amount: '3000',
      ),
    ];
    await s.saveDebt(d);
    await s.prefs.remove('alerts-m1');
    await s.generateDailyAlerts();
    expect(s.myNotices.any((n) => n.ref == 'inst:d2:i1:3'), isTrue);
  });

  test('الخط الزمني: كل الأحداث من الأحدث للأقدم ويبدأ بفتح الملف', () async {
    final s = await _state();
    final f = s.file('f1')!;
    final ev = s.timelineOf(f);
    expect(ev.length, greaterThan(3));
    for (var i = 1; i < ev.length; i++) {
      expect(ev[i - 1].at.isBefore(ev[i].at), isFalse);
    }
    expect(ev.any((e) => e.ref == 'form:fm1'), isTrue);
    expect(ev.any((e) => e.title.startsWith('فتح الملف')), isTrue);
  });

  test(
    'الملخص الأسبوعي: الخميس 10 مساءً، مرة لكل أسبوع، للمالك والمدير',
    () async {
      // الأحد 20 ديسمبر 2026 ← آخر موعد الخميس 17 ديسمبر 10 مساءً.
      expect(
        AppState.lastWeeklySlot(DateTime(2026, 12, 20, 9)),
        DateTime(2026, 12, 17, 22),
      );
      expect(
        AppState.lastWeeklySlot(DateTime(2026, 12, 24, 21, 59)),
        DateTime(2026, 12, 17, 22),
      );
      expect(
        AppState.lastWeeklySlot(DateTime(2026, 12, 24, 22)),
        DateTime(2026, 12, 24, 22),
      );
      final s = await _state();
      // أول فتح بعد التحديث يحدد البداية ولا يرسل ملخصاً قديماً.
      await s.weeklySummaryIfDue();
      expect(s.myNotices.any((n) => n.ref.startsWith('weekly:')), isFalse);
      await s.prefs.setString(
        'weeklyFrom-m1',
        DateTime(2020).toIso8601String(),
      );
      await s.weeklySummaryIfDue();
      await s.weeklySummaryIfDue();
      expect(s.myNotices.where((n) => n.ref.startsWith('weekly:')).length, 1);
      final w = s.weeklySummary(AppState.lastWeeklySlot(DateTime.now()));
      expect(w.to.difference(w.from).inDays, 7);
      final s3 = await _state('m3');
      await s3.prefs.setString(
        'weeklyFrom-m3',
        DateTime(2020).toIso8601String(),
      );
      await s3.weeklySummaryIfDue();
      expect(s3.myNotices.any((n) => n.ref.startsWith('weekly:')), isFalse);
    },
  );

  test('حذف الملف ينقل مديونياته للسلة ويرجعها معه', () async {
    final s = await _state();
    await s.saveDebt(DebtCase(id: 'd3', fileId: 'f2', amount: '5000'));
    await s.deleteOfficeFile(s.file('f2')!);
    expect(s.debt('d3'), isNull);
    await s.restoreTrash(s.trash.first);
    expect(s.debt('d3'), isNotNull);
  });
}
