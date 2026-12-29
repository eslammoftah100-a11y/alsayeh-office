import 'dart:io';

import 'package:flutter/foundation.dart';

/// للاختبارات: يجبر واجهة الكمبيوتر أو الموبايل.
@visibleForTesting
bool? debugDesktop;

/// نسخة الكمبيوتر (ويندوز). الموبايل لا يتأثر بأي فرع يعتمد عليها.
bool get isDesktop => debugDesktop ?? Platform.isWindows;
