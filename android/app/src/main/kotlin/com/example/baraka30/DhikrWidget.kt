package com.example.baraka30

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

class DhikrWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        render(context)
    }

    companion object {
        const val ADD = "com.example.baraka30.DHIKR_WIDGET_ADD"
        const val NEXT = "com.example.baraka30.DHIKR_WIDGET_NEXT"
        private const val FLAGS = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        // Also usable before the first visit to settings. No notification opt-in needed.
        private val defaults = listOf("glory" to "سُبْحَانَ اللهِ", "praise" to "الْحَمْدُ لِلَّهِ",
            "greater" to "اللهُ أَكْبَرُ", "tahlil" to "لَا إِلٰهَ إِلَّا اللَّهُ")

        @Synchronized
        fun render(context: Context, advance: Boolean = false) {
            val manager = AppWidgetManager.getInstance(context)
            val widgets = manager.getAppWidgetIds(ComponentName(context, DhikrWidget::class.java))
            if (widgets.isEmpty()) return
            val plan = DhikrReceiver.plan(context)
            val list = plan?.let { snapshot ->
                DhikrReceiver.cards(snapshot).map { it.getString("id") to it.getString("text") }
                    .filter { !it.first.startsWith("personal") || snapshot.optBoolean("widgetPersonal") }
            } ?: defaults
            val state = DhikrReceiver.state(context)
            val offset = state.getInt("widgetOffset", 0) + if (advance) 1 else 0
            val index = (System.currentTimeMillis() / 1_800_000L + offset) % maxOf(1, list.size)
            val current = list.getOrNull(index.toInt())
            val (id, text) = current ?: ("" to "Choose a phrase for Quick Dhikr in Daily reminders")
            val views = RemoteViews(context.packageName, R.layout.dhikr_widget)
            views.setTextViewText(R.id.dhikr_phrase, text)
            views.setTextViewText(R.id.dhikr_total, "Baraka · " + DhikrReceiver.today(context))
            views.setViewVisibility(R.id.dhikr_add, if (current == null) android.view.View.GONE else android.view.View.VISIBLE)
            views.setViewVisibility(R.id.dhikr_next, if (list.size < 2) android.view.View.GONE else android.view.View.VISIBLE)
            fun action(name: String) = PendingIntent.getBroadcast(context, 4812,
                Intent(context, DhikrReceiver::class.java).setAction(name).putExtra("id", id), FLAGS)
            views.setOnClickPendingIntent(R.id.dhikr_add, action(ADD))
            views.setOnClickPendingIntent(R.id.dhikr_next, action(NEXT))
            val token = if (state.getString("widgetId", null) == id) state.getLong("widget", 0)
                else java.util.UUID.randomUUID().mostSignificantBits and Long.MAX_VALUE
            state.edit().putLong("widget", token).putString("widgetId", id).putInt("widgetOffset", offset).apply()
            val open = Intent(context, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            if (current != null) open.setAction(DhikrReceiver.OPEN).putExtra("token", token)
            views.setOnClickPendingIntent(R.id.dhikr_phrase, PendingIntent.getActivity(context, 4812, open, FLAGS))
            manager.updateAppWidget(widgets, views)
        }
    }
}
