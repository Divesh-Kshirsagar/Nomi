package app.nomi.nomi

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import kotlin.math.roundToInt

class SavingsWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val count = context.getSharedPreferences("widget", Context.MODE_PRIVATE).getInt("days", -1)
        val views = RemoteViews(context.packageName, R.layout.savings_widget)
        if (count >= 0) {
            val percent = (count * 100.0 / 365).roundToInt()
            views.setTextViewText(R.id.percent, "$percent%")
            views.setContentDescription(R.id.percent, "$percent%, $count of 365 days")
            views.setProgressBar(R.id.progress, 365, count, false)
        }
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        views.setOnClickPendingIntent(R.id.card, PendingIntent.getActivity(
            context, 0, intent, PendingIntent.FLAG_IMMUTABLE
        ))
        manager.updateAppWidget(ids, views)
    }

    companion object {
        fun sync(context: Context, days: Int) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, SavingsWidget::class.java))
            // Only the day count is shared with the launcher. Never open the ledger here.
            context.getSharedPreferences("widget", Context.MODE_PRIVATE).edit().putInt("days", days).apply()
            if (ids.isNotEmpty()) SavingsWidget().onUpdate(context, manager, ids)
        }
    }
}
