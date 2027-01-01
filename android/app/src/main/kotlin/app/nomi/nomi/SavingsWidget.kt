package app.nomi.nomi

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import java.time.LocalDate

class SavingsWidget : AppWidgetProvider() {
    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, options: Bundle) {
        onUpdate(context, manager, intArrayOf(id))
    }

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val prefs = context.getSharedPreferences("widget", Context.MODE_PRIVATE)
        val count = prefs.getInt("days", 0)
        val next = prefs.getInt("next", 0)
        val last = prefs.getString("last", "")
        val today = LocalDate.now()
        val streak = if (last == today.toString() || last == today.minusDays(1).toString())
            prefs.getInt("streak", 0) else 0
        val intent = Intent(context, MainActivity::class.java).apply {
            action = OPEN
            flags = Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val tap = PendingIntent.getActivity(context, 1, intent, PendingIntent.FLAG_IMMUTABLE)
        for (id in ids) {
            val compact = manager.getAppWidgetOptions(id).getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH) < 220
            val views = RemoteViews(context.packageName, R.layout.savings_widget)
            views.setViewVisibility(R.id.pig, if (compact) View.GONE else View.VISIBLE)
            views.setTextViewText(R.id.saved, prefs.getString("saved", "Open Nomi"))
            val goal = prefs.getString("goal", "—")
            views.setTextViewText(R.id.detail, if (compact) "$count / 365" else "of $goal  ·  $count / 365")
            val status = when {
                count == 365 -> "Complete!"
                !compact && next > 0 -> "Next: Day $next"
                last == today.toString() -> "Saved today"
                else -> "Tap to save"
            }
            val badge = if (compact) "${streak}d" else "$streak-day streak"
            views.setTextViewText(R.id.status, "🔥 $badge  ·  $status")
            views.setProgressBar(R.id.progress, 365, count, false)
            views.setOnClickPendingIntent(R.id.card, tap)
            manager.updateAppWidget(id, views)
        }
    }

    companion object {
        const val OPEN = "app.nomi.nomi.OPEN_SAVINGS"
        fun sync(context: Context, data: Map<*, *>) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, SavingsWidget::class.java))
            val editor = context.getSharedPreferences("widget", Context.MODE_PRIVATE).edit()
            for (key in listOf("days", "next", "streak")) editor.putInt(key, data[key] as Int)
            for (key in listOf("last", "saved", "goal")) editor.putString(key, data[key] as String)
            editor.apply()
            if (ids.isNotEmpty()) SavingsWidget().onUpdate(context, manager, ids)
        }
    }
}
