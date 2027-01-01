package app.nomi.nomi

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.os.Build
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (intent.action == SavingsWidget.OPEN) channel?.invokeMethod("openSavings", null)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nomi/savings")
        channel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "sync" -> {
                    SavingsWidget.sync(this, call.arguments as Map<*, *>)
                    val open = intent.action == SavingsWidget.OPEN
                    if (open) intent.action = null
                    result.success(open)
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
