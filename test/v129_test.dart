import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:alsayeh_office/data/local_repository.dart';
import 'package:alsayeh_office/data/models.dart';
import 'package:alsayeh_office/data/repository.dart';
import 'package:alsayeh_office/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// مستودع يحاكي وصول مرفق من المزامنة أثناء حفظ مرفق الطلب.
class _RacyRepo extends LocalRepository {
  _RacyRepo(Directory d) : super(rootOverride: d);
  AppState? state;
  bool fired = false;
  @override
  Future<void> upsert(String collection, Map<String, dynamic> item) async {
    await super.upsert(collection, item);
    if (!fired && collection == Col.attachments && item['mime'] == 'pdf' && state != null) {
      fired = true;
      state!.attachments.add(Attachment(id: 'from-sync', fileId: 'f1', name: 'مرفق من زميل', mime: 'image', localPath: '', size: 1, addedBy: 'm2'));
    }
  }
}

Future<AppState> _state(LocalRepository repo) async {
  SharedPreferences.setMockInitialValues({
    'firstOpenDone': true,
    'sessionUserId': 'm1',
    'lastBackupAt': DateTime.now().toIso8601String(),
  });
  final s = AppState(repository: repo, demoMode: true);
  await s.init();
  return s;
}

Uint8List _b(int n) => Uint8List.fromList([37, 80, 68, 70, n]);

void main() {
  test('1.29: ملف الطلب يرتبط بالمرفق الذي أُنشئ له حتى لو وصل مرفق من المزامنة في نفس اللحظة', () async {
    final repo = _RacyRepo(Directory.systemTemp.createTempSync('alsayeh_v129a'));
    final s = await _state(repo);
    repo.state = s;
    final def = s.requestTemplates.first;
    final r = (await s.saveRequest(def: def, values: {'taxpayer': 'ممول'}, title: 'طلب اختبار', f: s.file('f1')))!;
    await s.attachRequestFiles(r, () async => (_b(1), _b(2)));
    expect(repo.fired, isTrue);
    final pdf = s.attachments.firstWhere((a) => a.id == r.pdfId);
    final word = s.attachments.firstWhere((a) => a.id == r.wordId);
    expect(pdf.mime, 'pdf');
    expect(word.mime, 'word');
    expect(pdf.name, 'طلب اختبار');
  });

  test('1.29: تعديل الطلب مرتين بسرعة: الملفات النهائية من آخر تعديل', () async {
    final s = await _state(LocalRepository(rootOverride: Directory.systemTemp.createTempSync('alsayeh_v129b')));
    final def = s.requestTemplates.first;
    final r = (await s.saveRequest(def: def, values: {'taxpayer': 'أول'}, title: 'طلب', f: s.file('f1')))!;
    final gate = Completer<void>();
    final built = <String>[];
    final first = s.attachRequestFiles(r, () async {
      await gate.future;
      built.add('أول');
      return (_b(1), _b(1));
    });
    await Future<void>.delayed(Duration.zero);
    await s.saveRequest(def: def, values: {'taxpayer': 'ثاني'}, title: 'طلب', f: s.file('f1'), editing: r);
    final second = s.attachRequestFiles(r, () async {
      built.add('ثاني');
      return (_b(2), _b(2));
    });
    gate.complete();
    await Future.wait([first, second]);
    expect(built.last, 'ثاني');
    final pdf = s.attachments.firstWhere((a) => a.id == r.pdfId);
    expect(File(pdf.localPath).readAsBytesSync().last, 2);
    expect(s.requestFilesPending, isEmpty);
    // ملفا التعديل الأول لا يُضافان (لا تكرار فوق المعتاد)
    expect(s.attachments.where((a) => a.name == 'طلب' && a.mime == 'pdf').length, 1);
  });
}
