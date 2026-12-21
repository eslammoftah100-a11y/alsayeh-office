import 'dart:io';
import 'dart:typed_data';

import 'package:alsayeh_office/data/local_repository.dart';
import 'package:alsayeh_office/data/models.dart';
import 'package:alsayeh_office/screens/mail_screen.dart';
import 'package:alsayeh_office/screens/tasks_screen.dart';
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
      rootOverride: Directory.systemTemp.createTempSync('alsayeh_v111'),
    ),
    demoMode: true,
  );
  await s.init();
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('النسخ الاحتياطي: 11 مساءً، ولو فات الموعد تُعمل عند أول فتح', () {
    final at22 = DateTime(2026, 12, 20, 22, 0);
    final at2310 = DateTime(2026, 12, 20, 23, 10);
    expect(AppState.lastBackupSlot(at22), DateTime(2026, 12, 19, 23));
    expect(AppState.lastBackupSlot(at2310), DateTime(2026, 12, 20, 23));
    expect(AppState.backupDue(DateTime(2026, 12, 19, 23, 5), at22), isFalse);
    expect(AppState.backupDue(DateTime(2026, 12, 19, 23, 5), at2310), isTrue);
    expect(
      AppState.backupDue(DateTime(2026, 12, 18, 10), DateTime(2026, 12, 20, 9)),
      isTrue,
      reason: 'فات موعد أمس والتطبيق مقفول',
    );
    expect(AppState.backupDue(null, at22), isTrue);
    expect(AppState.nextBackupSlot(at22), DateTime(2026, 12, 20, 23));
    expect(AppState.backupKeep, 15);
  });

  test('مجالات العمل بلا الوقاية الجنائية', () {
    expect(kWorkAreas, [
      'المنازعات والطعون',
      'التحصيل والحجز',
      'الاستشارات والعقود',
    ]);
  });

  test('اسم الملف الحقيقي ونوعه وامتداد Word', () {
    final d = PickedDoc(
      'الكتاب الدوري 12.docx',
      Uint8List(1),
      mimeOfName('الكتاب الدوري 12.docx'),
    );
    expect(d.mime, 'word');
    expect(d.realName, 'الكتاب الدوري 12');
    expect(d.ext, 'docx');
    expect(
      PickedDoc('x.jpg', Uint8List(1), 'image', fromCamera: true).realName,
      '',
    );
    expect(mimeOfName('a.PDF'), 'pdf');
    expect(mimeOfName('a.doc'), 'word');
    expect(AppState.storageName('عقد', 'word', 'doc'), 'عقد.doc');
    expect(AppState.storageName('عقد', 'pdf', ''), 'عقد.pdf');
    final a = Attachment(
      id: '1',
      fileId: 'f',
      name: 'مذكرة',
      mime: 'word',
      localPath: '',
      ext: 'docx',
    );
    expect(a.shareName, 'مذكرة.docx');
    expect(a.kindLabel, 'Word');
    final r = Attachment.fromMap(a.toMap());
    expect(r.ext, 'docx');
    expect(r.isWord, isTrue);
  });

  test('المهمة تحمل رقم السجل، والنص الافتراضي حسب نوعه', () async {
    final s = await _state();
    final t = TaskItem(
      id: 'a',
      fileId: 'f1',
      formId: 'fm1',
      title: 'x',
      assigneeId: 'm3',
      assignedById: 'm1',
      due: DateTime(2027, 1, 1),
    );
    expect(TaskItem.fromMap(t.toMap()).formId, 'fm1');
    expect(TaskItem.fromMap({'id': 'b', 'title': 'y'}).formId, '');
    expect(
      defaultTaskTitle(s.forms.firstWhere((x) => x.id == 'fm1')),
      'اتخاذ اللازم نحو الطعن',
    );
    expect(
      defaultTaskTitle(s.forms.firstWhere((x) => x.id == 'fm6')),
      'تقديم المستندات',
    );
  });

  test('زيادة المهلة وتعديلها وإشعار العضو، ومرفقات المهمة', () async {
    final s = await _state();
    final t = TaskItem(
      id: 'tz',
      fileId: 'f1',
      formId: 'fm1',
      title: 'اتخاذ اللازم نحو الطعن',
      assigneeId: 'm3',
      assignedById: 'm1',
      due: DateTime(2027, 1, 10),
    );
    await s.assignTask(t);
    expect(s.openTasksOf(formId: 'fm1').map((x) => x.id), contains('tz'));
    expect(s.openTasksOf(fileId: 'f1').map((x) => x.id), contains('tz'));
    await s.setTaskDue(t, DateTime(2027, 1, 13), extend: true);
    expect(t.due, DateTime(2027, 1, 13));
    expect(
      s.notices.any((n) => n.userId == 'm3' && n.title == 'تم زيادة المهلة'),
      isTrue,
    );
    await s.addTaskAttachments(t, [
      PickedDoc('صحيفة.pdf', Uint8List.fromList([1, 2]), 'pdf')
        ..customName = 'صحيفة الطعن',
    ]);
    final atts = s.attachmentsOfTask('tz');
    expect(atts.single.name, 'صحيفة الطعن');
    expect(atts.single.fileId, 'f1');
    final g = TaskItem(
      id: 'tg',
      title: 'عامة',
      assigneeId: 'm3',
      assignedById: 'm1',
      due: DateTime(2027, 1, 10),
    );
    await s.assignTask(g);
    await s.addTaskAttachments(g, [
      PickedDoc('img.jpg', Uint8List.fromList([1]), 'image', fromCamera: true),
    ]);
    expect(s.attachmentsOfTask('tg').single.name, 'مرفق المهمة 1');
    expect(s.attachmentsOfTask('tg').single.fileId, kNoFileId);
  });

  test('بريد الضرائب: ربط الرسالة بالعميل من بريده أو برقم التسجيل', () async {
    final s = await _state();
    final byMail = MailMsg(
      id: '1',
      at: DateTime.now(),
      from: 'x',
      to: 'Info@Example.com',
      subject: 's',
      body: '',
    );
    expect(s.mailClientOf(byMail)?.id, 'c1');
    expect(s.mailFileOf(byMail)?.id, 'f1');
    final byReg = MailMsg(
      id: '2',
      at: DateTime.now(),
      from: 'x',
      to: 'other@example.com',
      subject: 'إخطار',
      body: 'رقم التسجيل ٣٤٥-٦٧٨-٩١٢',
    );
    expect(s.mailFileOf(byReg)?.id, 'f3');
    expect(s.mailClientOf(byReg)?.id, 'c4');
    final none = MailMsg(
      id: '3',
      at: DateTime.now(),
      from: 'x',
      to: 'z@example.com',
      subject: 'رقم 1234567890',
      body: '',
    );
    expect(s.mailClientOf(none), isNull);
    final c1 = s.client('c1')!;
    expect(s.isMailLinked(c1), isFalse);
    s.mailCodes = [
      MailFwdCode(
        email: 'info@example.com',
        code: '987654321',
        at: DateTime.now(),
      ),
    ];
    expect(s.isMailLinked(c1), isTrue);
    expect(s.fwdCodeOf('INFO@example.com')?.code, '987654321');
    expect(MailMsg.fromMap(byMail.toMap()).to, 'Info@Example.com');
  });

  test('بريد الضرائب في النسخة المحلية: لا خادم', () async {
    final s = await _state();
    await s.fetchMail();
    expect(s.mailStatus, 'local');
    expect(s.canSeeMail, isTrue);
  });

  test(
    'إرشادات العميل تحمل بريد المكتب وعنوان المرسل والأزرار بالإنجليزية',
    () {
      final txt = clientMailGuideText(
        office: 'office@example.com',
        sender: 'sap@example.com',
      );
      expect(txt, contains('office@example.com'));
      expect(txt, contains('sap@example.com'));
      expect(txt, contains('Forwarding and POP/IMAP'));
      expect(txt, contains('Create filter'));
      expect(txt, isNot(contains('ًا')), reason: 'التنوين على الألف «اً»');
    },
  );
}
