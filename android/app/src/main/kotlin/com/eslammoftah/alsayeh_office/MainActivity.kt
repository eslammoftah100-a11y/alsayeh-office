package com.eslammoftah.alsayeh_office

import android.content.Intent
import android.os.Build
import android.provider.CalendarContract
import android.provider.Settings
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
                } else if (call.method == "deviceInfo") {
                    // 1.64: اسم الجهاز كما في إعداداته (أو الشركة والموديل)، وهل هو تابلت. لا يحتاج أي صلاحية.
                    val maker = Build.MANUFACTURER.replaceFirstChar { it.uppercase() }
                    val model = if (Build.MODEL.startsWith(maker, true)) Build.MODEL else "$maker ${Build.MODEL}"
                    val name = try { Settings.Global.getString(contentResolver, "device_name") } catch (e: Exception) { null }
                    result.success(mapOf(
                        "name" to (if (name.isNullOrBlank()) model else name),
                        "tablet" to (resources.configuration.smallestScreenWidthDp >= 600),
                    ))
                } else if (call.method == "addToCalendar") {
                    // 1.21: «أضف لتقويمي» يفتح شاشة موعد جديد في تقويم الموبايل مملوءة بالبيانات،
                    // والمستخدم يضغط «حفظ» بنفسه. لا يحتاج أي صلاحية.
                    try {
                        val begin = (call.argument<Number>("begin") ?: 0).toLong()
                        val end = (call.argument<Number>("end") ?: begin).toLong()
                        val intent = Intent(Intent.ACTION_INSERT)
                            .setData(CalendarContract.Events.CONTENT_URI)
                            .putExtra(CalendarContract.EXTRA_EVENT_BEGIN_TIME, begin)
                            .putExtra(CalendarContract.EXTRA_EVENT_END_TIME, end)
                            .putExtra(CalendarContract.EXTRA_EVENT_ALL_DAY, call.argument<Boolean>("allDay") ?: true)
                            .putExtra(CalendarContract.Events.TITLE, call.argument<String>("title") ?: "")
                            .putExtra(CalendarContract.Events.DESCRIPTION, call.argument<String>("details") ?: "")
                        startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.success(false)
                    }
                } else {
                    result.notImplemented()
                }
            }
    }
}
