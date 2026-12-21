package com.eslammoftah.alsayeh_office

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// FlutterFragmentActivity مطلوبة للدخول بالبصمة (local_auth).
class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // الخروج أثناء تنزيل التحديث: نقل التطبيق للخلفية بدل إغلاقه، فيكمل التنزيل.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "alsayeh/app")
            .setMethodCallHandler { call, result ->
                if (call.method == "moveToBack") {
                    moveTaskToBack(true)
                    result.success(true)
                } else {
                    result.notImplemented()
                }
            }
    }
}
