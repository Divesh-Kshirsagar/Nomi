package app.nomi.nomi

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

class SavingsWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val prefs = context.getSharedPreferences("widget", Context.MODE_PRIVATE)
        val count = prefs.getInt("days", 0).coerceIn(0, 365)
        if (prefs.contains("saved")) storeDays(context, count)
        val intent = Intent(context, MainActivity::class.java).apply {
            action = OPEN
            flags = Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val tap = PendingIntent.getActivity(context, 1, intent, PendingIntent.FLAG_IMMUTABLE)
        val views = RemoteViews(context.packageName, R.layout.savings_widget)
        views.setTextViewText(R.id.days, context.getString(R.string.widget_days, count))
        views.setProgressBar(R.id.progress, 365, count, false)
        views.setOnClickPendingIntent(R.id.card, tap)
        manager.updateAppWidget(ids, views)
    }

    companion object {
        const val OPEN = "app.nomi.nomi.OPEN_SAVINGS"

        private fun storeDays(context: Context, days: Int) {
            // Drop financial amounts and other fields cached by previous versions.
            context.getSharedPreferences("widget", Context.MODE_PRIVATE)
                .edit().clear().putInt("days", days.coerceIn(0, 365)).apply()
        }

        fun sync(context: Context, days: Int) {
            storeDays(context, days)
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, SavingsWidget::class.java))
            if (ids.isNotEmpty()) SavingsWidget().onUpdate(context, manager, ids)
        }
    }
}
