import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:open_filex/open_filex.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/platform.dart';

/// يفتح ملفاً بالبرنامج المناسب على الجهاز. على الويندوز: البرنامج الافتراضي للامتداد.
Future<bool> openPath(String path, {String? type}) async {
  if (isDesktop) {
    try {
      return await launchUrl(Uri.file(path, windows: Platform.isWindows));
    } catch (_) {
      return false;
    }
  }
  final res = await OpenFilex.open(path, type: type);
  return res.type == ResultType.done;
}

/// «تحميل» على الكمبيوتر: نافذة «حفظ باسم». يرجع false لو أُلغيت.
Future<bool> saveAs(String name, Uint8List bytes) async {
  final safe = name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
  final out = await FilePicker.saveFile(fileName: safe, bytes: bytes);
  return out != null;
}
