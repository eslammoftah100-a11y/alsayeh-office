import 'dart:io';

import 'package:alsayeh_office/data/local_repository.dart';
import 'package:alsayeh_office/data/models.dart';
import 'package:alsayeh_office/data/permissions.dart';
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
      rootOverride: Directory.systemTemp.createTempSync('alsayeh_v119'),
    ),
    demoMode: true,
  );
  await s.init();
  return s;
}

Future<void> _as(AppState s, String id) async {
  await s.logout();
  s.loginAs(s.member(id)!);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'الأعضاء الحاليون بلا صلاحيات محفوظة يأخذون ما كانوا يقدرون عليه + البريد',
    () async {
      final s = await _state();
      final m3 = s.member('m3')!;
      expect(m3.perms, isNull);
      final p = effectivePerms(m3);
      expect(p, kLegacyStaffPerms);
      expect(p.contains('mail.view'), isTrue);
      expect(p.contains('clients.add'), isTrue);
      expect(p.contains('clients.delete'), isFalse);
      expect(p.contains('tasks.assign'), isFalse);
      expect(effectivePerms(s.member('m2')!).length, kAllPerms.where((k) => !isOwnerGrant(k)).length);
      expect(effectivePerms(s.member('m1')!).length, kAllPerms.length);
    },
  );

  test('عضو جديد يأخذ قالب وظيفته، والوظيفة الجديدة قالب «موظف»', () async {
    final s = await _state();
    final a = Member(
      id: 'n1',
      name: 'محاسب جديد',
      phone: '01000000099',
      passwordHash: 'x',
      role: Role.staff,
      job: 'محاسب',
    );
    await s.saveMember(a);
    expect(a.perms!.toSet(), kDefaultJobTemplates['محاسب']);
    final b = Member(
      id: 'n2',
      name: 'سكرتير',
      phone: '01000000098',
      passwordHash: 'x',
      role: Role.staff,
      job: 'سكرتارية',
    );
    await s.saveMember(b);
    expect(b.perms!.toSet(), kDefaultJobTemplates['موظف']);
    expect(b.perms!.contains('mail.view'), isTrue); // البريد للجميع افتراضياً
  });

  test('من يعدّل الصلاحيات: المالك للجميع، والمدير للأعضاء فقط', () async {
    final s = await _state();
    expect(s.canEditPermsOf(s.member('m1')!), isFalse);
    expect(s.canEditPermsOf(s.member('m2')!), isTrue);
    expect(s.canEditPermsOf(s.member('m3')!), isTrue);
    await _as(s, 'm2');
    expect(s.canEditPermsOf(s.member('m3')!), isTrue);
    expect(s.canEditPermsOf(s.member('m2')!), isFalse);
    expect(s.canEditPermsOf(s.member('m1')!), isFalse);
    await _as(s, 'm3');
    expect(s.canEditPermsOf(s.member('m4')!), isFalse);
  });

  test(
    'الملف السري يختفي بكل ما يتبعه عمن لم يُختر، ويظهر للمختار وللمدير',
    () async {
      final s = await _state();
      final f = s.file('f1')!;
      final formsOfF1 = s.forms.where((x) => x.fileId == 'f1').length;
      expect(formsOfF1, greaterThan(0));
      await s.setFileConfidential(f, true, {'m5'});
      // المحامي: لا ملف ولا نماذج ولا مهام ولا مرفقات.
      await _as(s, 'm3');
      expect(s.file('f1'), isNull);
      expect(s.forms.where((x) => x.fileId == 'f1'), isEmpty);
      expect(s.tasks.where((x) => x.fileId == 'f1'), isEmpty);
      expect(s.attachments.where((x) => x.fileId == 'f1'), isEmpty);
      // المحاسب عنده مهمة على الملف لكنه ليس ضمن من اختارهم المالك.
      await _as(s, 'm4');
      expect(s.file('f1'), isNull);
      // المختار يراه كاملاً.
      await _as(s, 'm5');
      expect(s.file('f1'), isNotNull);
      expect(s.forms.where((x) => x.fileId == 'f1').length, formsOfF1);
      // المدير يرى كل الملفات السرية.
      await _as(s, 'm2');
      expect(s.file('f1'), isNotNull);
    },
  );

  test(
    'ملف سري من قبل 1.19 بلا قائمة: يراه من عنده مهمة عليه كما كان',
    () async {
      final s = await _state();
      final f = s.file('f1')!;
      f.confidential = true; // حُفظ قديماً بلا «viewers»
      await s.saveFile(f);
      expect(f.viewersSet, isFalse);
      await _as(s, 'm4'); // عنده مهمة على f1 في البيانات التوضيحية
      expect(s.file('f1'), isNotNull);
      await _as(s, 'm3');
      expect(s.file('f1'), isNull);
    },
  );

  test('إلغاء «عرض» بند يخفيه، والصلاحيات المعدّلة تُحفظ', () async {
    final s = await _state();
    final m3 = s.member('m3')!;
    final p = effectivePerms(m3)
      ..removeAll(permSection('taxFiles')!.keys)
      ..remove('mail.view');
    await s.setMemberPerms(m3, p);
    expect(s.member('m3')!.perms!.contains('taxFiles.add'), isFalse);
    await _as(s, 'm3');
    expect(s.files.where((f) => f.isTax), isEmpty);
    expect(s.files.where((f) => !f.isTax), isNotEmpty);
    expect(s.canSeeMail, isFalse);
    expect(s.can('clients.add'), isTrue);
  });

  test('normalizePerms: الإضافة أو التعديل أو الحذف تشغّل «عرض»', () {
    expect(normalizePerms({'clients.delete'}), {
      'clients.delete',
      'clients.view',
    });
    expect(normalizePerms({'tasks.assign'}), {'tasks.assign'});
    expect(normalizePerms({'غير موجود'}), isEmpty);
  });

  test('جدول الخادم (server/Code.gs) يطابق جدول التطبيق والقيم القديمة', () {
    final src = File('server/Code.gs').readAsStringSync();
    final block = src.substring(
      src.indexOf('var PERM_SECTIONS = {'),
      src.indexOf('};', src.indexOf('var PERM_SECTIONS = {')),
    );
    final server = <String>{};
    for (final m in RegExp(
      r"'?([a-zA-Z]+)'?: \[([^\]]*)\]",
    ).allMatches(block)) {
      for (final a in RegExp(r"'([a-zA-Z]+)'").allMatches(m.group(2)!)) {
        server.add('${m.group(1)}.${a.group(1)}');
      }
    }
    expect(server, kAllPerms.toSet());
    final legacyBlock = src.substring(
      src.indexOf('var LEGACY_STAFF = [].concat('),
      src.indexOf(');', src.indexOf('var LEGACY_STAFF = [].concat(')),
    );
    final legacy = <String>{};
    for (final m in RegExp(
      r"secs\('([a-zA-Z]+)', \[([^\]]*)\]\)",
    ).allMatches(legacyBlock)) {
      for (final a in RegExp(r"'([a-zA-Z]+)'").allMatches(m.group(2)!)) {
        legacy.add('${m.group(1)}.${a.group(1)}');
      }
    }
    expect(normalizePerms(legacy), kLegacyStaffPerms);
  });
}
