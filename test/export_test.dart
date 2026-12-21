import 'dart:io';

import 'package:alsayeh_office/data/local_repository.dart';
import 'package:alsayeh_office/services/export_service.dart';
import 'package:alsayeh_office/state/app_state.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// يولّد كل مخرجات PDF وExcel إلى build/exports لمراجعتها بصرياً.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('generate all exports', () async {
    Future<void> fam(String name, List<String> files) async {
      final l = FontLoader(name);
      for (final f in files) {
        l.addFont(
          Future.value(
            ByteData.sublistView(File('assets/fonts/$f').readAsBytesSync()),
          ),
        );
      }
      await l.load();
    }

    await fam('IBMPlexSansArabic', [
      'IBMPlexSansArabic-Regular.ttf',
      'IBMPlexSansArabic-Medium.ttf',
      'IBMPlexSansArabic-SemiBold.ttf',
      'IBMPlexSansArabic-Bold.ttf',
    ]);
    SharedPreferences.setMockInitialValues({
      'firstOpenDone': true,
      'biometricAsked': true,
      'sessionUserId': 'm1',
    });
    final s = AppState(
      repository: LocalRepository(
        rootOverride: Directory.systemTemp.createTempSync('alsayeh_exp'),
      ),
      demoMode: true,
    );
    await s.init();
    final out = Directory('build/exports')..createSync(recursive: true);
    final t = DateTime.now();
    final reports = <String, Report>{
      'clients': clientsReport(s, s.clients, 'الكل'),
      'files': filesReport(s, s.visibleFiles),
      'forms': formsReport(s, s.forms),
      'obligations': obligationsReport(
        s,
        s.allReturns(
          DateTime(t.year, t.month, 1),
          DateTime(t.year, t.month + 2, 0),
        ),
        'الشهر الحالي والقادم',
      ),
      'tasks': tasksReport(s, s.assignedTasks),
      'summary': summaryReport(s),
      'log': logReport(s, s.logEntries),
      'offices': taxOfficesReport(s.taxOffices, 'الكل'),
      for (final f in s.files) 'file_${f.codeLabel}': fileReport(s, f),
    };
    for (final e in reports.entries) {
      File('${out.path}/${e.key}.pdf').writeAsBytesSync(
        await buildPdf(e.value, s.me?.name ?? 'أ. إسلام السايح'),
      );
      File(
        '${out.path}/${e.key}.xlsx',
      ).writeAsBytesSync(buildExcel(e.value, s.me?.name ?? 'أ. إسلام السايح'));
    }
    debugPrint('exported ${reports.length}');
  });
}
