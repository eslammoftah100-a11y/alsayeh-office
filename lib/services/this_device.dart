import 'dart:io';

import 'package:flutter/services.dart';

/// 1.64: اسم هذا الجهاز ونوعه كما يظهران في «أجهزتي».
Future<({String name, String type})> readThisDevice() async {
  if (Platform.isWindows) return (name: Platform.localHostname, type: 'p');
  try {
    final r = await const MethodChannel('alsayeh/app').invokeMapMethod<String, dynamic>('deviceInfo').timeout(const Duration(seconds: 2));
    return (name: '${r?['name'] ?? ''}'.trim(), type: r?['tablet'] == true ? 't' : 'm');
  } catch (_) {
    return (name: '', type: 'm');
  }
}
