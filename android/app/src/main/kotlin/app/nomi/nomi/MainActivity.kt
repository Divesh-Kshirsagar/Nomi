package app.nomi.nomi

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nomi/savings").setMethodCallHandler { call, result ->
            when (call.method) {
                "sync" -> {
                    SavingsWidget.sync(this, call.arguments as Int)
                    result.success(null)
                }
                "pin" -> {
                    val manager = AppWidgetManager.getInstance(this)
                    result.success(Build.VERSION.SDK_INT >= 26 && manager.isRequestPinAppWidgetSupported &&
                        manager.requestPinAppWidget(ComponentName(this, SavingsWidget::class.java), null, null))
                }
                else -> result.notImplemented()
            }
        }
    }
}
