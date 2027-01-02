import 'dart:io';

import 'package:alsayeh_office/core/build_flags.dart';
import 'package:alsayeh_office/core/platform.dart';
import 'package:alsayeh_office/core/palette.dart';
import 'package:alsayeh_office/services/update_service.dart';
import 'package:alsayeh_office/services/window.dart';
import 'package:alsayeh_office/widgets/title_bar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// عزل تجريبية ويندوز عن الأساسية: كل اسم يفصل بينهما على نفس الجهاز.
void main() {
  tearDown(() => debugDesktop = false);

  test('installer, data folder, stored key and window name are the trial\'s own', () {
    final iss = File('installer/alsayeh.iss').readAsStringSync();
    expect(iss, contains('AppId={{3A9D2F71-8C44-4B1E-A0D6-5E2B9C7F4A13}'));
    expect(iss, isNot(contains('7C1E6A52')));
    expect(iss, contains('#define AppName "السايح تجريبية"'));
    expect(iss, contains(r'DefaultDirName={localappdata}\Programs\AlsayehTrial'));
    expect(File('windows/runner/Runner.rc').readAsStringSync(), contains('VALUE "ProductName", "alsayeh_office_trial"'));
    expect(File('windows/CMakeLists.txt').readAsStringSync(), contains('set(STORAGE_PREFIX "alsayeh_office_trial")'));
    expect(File('windows/runner/main.cpp').readAsStringSync(), contains('UseOwnTempFolder();'));
    expect(kOsTitle, 'السايح تجريبية');
    expect(kSyncUrl, isEmpty);
  });

  test('on Windows it updates from latest-trial-windows.json alone', () {
    debugDesktop = true;
    expect(UpdateService.latestUrl, endsWith('/trial-updates/latest-trial-windows.json'));
  });

  testWidgets('the drawn title bar carries the trial tag', (t) async {
    debugDesktop = true;
    customTitleBar.value = true;
    addTearDown(() => customTitleBar.value = false);
    await t.pumpWidget(MaterialApp(home: TitleFrame(palette: AppPalette.all.first, child: const SizedBox())));
    expect(find.byKey(const Key('trial-tag')), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
