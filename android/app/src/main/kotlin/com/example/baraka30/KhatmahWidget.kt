package com.example.baraka30

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import org.json.JSONObject
import java.time.LocalDate

class KhatmahWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        render(context)
    }
    companion object {
        fun render(context: Context, data: JSONObject? = null) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, KhatmahWidget::class.java))
            if (ids.isEmpty()) return
            val snapshot = data ?: JSONObject(context
                .getSharedPreferences("FlutterSharedPreferences", 0).getString("flutter.khatmah.v1", "{}") ?: "{}")
            val layout = RemoteViews(context.packageName, R.layout.khatmah_widget)
            val label = snapshot.optJSONObject("widget")?.optString(LocalDate.now().toString())
            layout.setTextViewText(R.id.khatmah_assignment, if (label.isNullOrBlank()) "Open your reading plan" else label)
            val open = Intent(context, MainActivity::class.java).setAction(KhatmahReceiver.OPEN)
                .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            layout.setOnClickPendingIntent(R.id.khatmah_open, PendingIntent.getActivity(context, 4712, open,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
            manager.updateAppWidget(ids, layout)
        }
    }
}
