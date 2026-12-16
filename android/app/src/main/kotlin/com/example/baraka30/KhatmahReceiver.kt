package com.example.baraka30

import android.app.*
import android.content.*
import android.os.Build
import org.json.JSONObject
import java.time.LocalDate
import java.time.ZoneId

/** Re-read the committed plan at delivery, including after a cold boot.
 * The PendingIntent carries no progress, page number or message text. */
class KhatmahReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val pending = goAsync()
        worker.execute {
            try {
                handle(context.applicationContext, intent)
            } finally {
                pending.finish()
            }
        }
    }

    private fun handle(context: Context, intent: Intent) {
        try {
            if (intent.action == SNOOZE) {
                val minutes = intent.getIntExtra("minutes", 0)
                val key = intent.getStringExtra("key") ?: return
                if (minutes !in listOf(15, 30, 60)) return
                val state = context.getSharedPreferences(CHANNEL, 0)
                if (state.getString("last", null) != key || !state.contains("posted")) return
                state.edit().putString("snoozeKey", key)
                    .putLong("until", System.currentTimeMillis() + minutes * 60_000L)
                    .remove("posted").apply()
            }
            refresh(context, if (intent.action == FIRE) intent.getStringExtra("key") else null)
        } catch (e: Exception) {
                android.util.Log.w("Baraka", "Reading reminder unavailable")
        }
    }

    companion object {
        // App edits and broadcasts share one writer. Parsing a long projection
        // and talking to AlarmManager must not block Android's UI thread.
        private val worker = java.util.concurrent.Executors.newSingleThreadExecutor()
        fun sync(context: Context, done: (Boolean) -> Unit) {
            val app = context.applicationContext
            worker.execute {
                val allowed = try {
                    refresh(app)
                } catch (e: Exception) {
                android.util.Log.w("Baraka", "Could not schedule reading reminder")
                    false
                }
                done(allowed)
            }
        }

        private const val FIRE = "com.example.baraka30.KHATMAH"
        private const val SNOOZE = "com.example.baraka30.KHATMAH_LATER"
        const val OPEN = "com.example.baraka30.RESUME_KHATMAH"
        private const val CHANNEL = "khatmah_goals"
        private const val ID = 4711
        private const val FLAGS = PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT

        fun scheduled(context: Context): Map<String,Any>? {
            val state = context.getSharedPreferences(CHANNEL, 0)
            val key = state.getString("armed", null) ?: return null
            return mapOf("key" to key, "at" to state.getLong("armedAt", 0L))
        }

        fun refresh(context: Context, fired: String? = null): Boolean {
            val manager = context.getSystemService(NotificationManager::class.java)
            val alarm = context.getSystemService(AlarmManager::class.java)
            fun alarmIntent(key: String) = PendingIntent.getBroadcast(context, ID,
                Intent(context, KhatmahReceiver::class.java).setAction(FIRE).putExtra("key", key), FLAGS)

            val now = System.currentTimeMillis()
            val zone = ZoneId.systemDefault()
            val today = LocalDate.now(zone)
            // The app uses the legacy SharedPreferences API. A single JSON
            // value holds both the page ledger and its projected reminders.
            val data = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                .getString("flutter.khatmah.v1", null) ?: run {
                    alarm.cancel(alarmIntent(""))
                    manager.cancel(ID)
                    context.getSharedPreferences(CHANNEL, 0).edit().clear().apply()
                    return true
                }
            val snapshot = JSONObject(data)
            KhatmahWidget.render(context, snapshot)
            val events = snapshot.getJSONObject("events")
            val prefs = snapshot.optJSONObject("quiet")
            fun quiet(at: Long): Boolean {
                val from = prefs?.optInt("from", -1) ?: -1
                val to = prefs?.optInt("to", -1) ?: -1
                if (from < 0 || to < 0 || from == to) return false
                val local = java.time.Instant.ofEpochMilli(at).atZone(zone)
                val minute = local.hour * 60 + local.minute
                return if (from < to) minute in from until to else minute >= from || minute < to
            }
            val state = context.getSharedPreferences(CHANNEL, Context.MODE_PRIVATE)
            val posted = state.getString("posted", null)
            val snoozed = state.getString("snoozeKey", null)
            val until = state.getLong("until", 0L)
            val slots = mutableListOf<KhatmahQueue.Slot>()
            val messages = mutableMapOf<String, JSONObject>()
            var stillRelevant = false
            val last = state.getString("last", null)
            val lastAt = state.getLong("lastAt", 0L).takeIf { it <= now } ?: 0L
            val armed = state.getString("armed", null)
            fun localDate(at: Long) = java.time.Instant.ofEpochMilli(at).atZone(zone).toLocalDate()
            for (date in events.keys().asSequence().sorted()) {
                val day = LocalDate.parse(date)
                if (day.isBefore(today)) continue
                val rows = events.getJSONArray(date)
                for (i in 0 until rows.length()) {
                    val row = rows.getJSONObject(i)
                    val slot = row.getInt("slot")
                    val at = if (row.has("minute")) {
                        val minutes = row.getInt("minute")
                        day.atTime(minutes / 60, minutes % 60).atZone(zone).toInstant().toEpochMilli()
                    } else row.getLong("at")
                    if (localDate(at) != day || quiet(at)) continue
                    val key = "$date/$slot"
                    if (day == today && posted == key + row.getString("title") + row.getString("body")) {
                        stillRelevant = true
                    }
                    slots.add(KhatmahQueue.Slot(key, at))
                    messages[key] = row
                }
                // A late night delivery can suppress the first minutes of tomorrow.
                if (day > today && slots.any { it.time >= now + KhatmahQueue.spacing }) break
            }
            val decision = KhatmahQueue.choose(slots, now, armed ?: fired, last, lastAt,
                snoozed?.takeIf { until > 0 && localDate(until) == today && !quiet(until) }, until, quiet(now))
            val editor = state.edit()
            if (!decision.keepSnooze) editor.remove("snoozeKey").remove("until")
            if (!stillRelevant || quiet(now)) {
                manager.cancel(ID)
                editor.remove("posted")
            }
            editor.remove("armed").remove("armedAt").apply()
            alarm.cancel(alarmIntent(""))
            if (events.length() == 0) return true
            if (Build.VERSION.SDK_INT >= 26) {
                manager.createNotificationChannel(NotificationChannel(CHANNEL,
                    snapshot.optString("channelLabel", "Khatmah goals"), NotificationManager.IMPORTANCE_DEFAULT).apply {
                    lockscreenVisibility = Notification.VISIBILITY_SECRET
                })
                if (manager.getNotificationChannel(CHANNEL).importance == NotificationManager.IMPORTANCE_NONE) return false
            }
            if (Build.VERSION.SDK_INT >= 24 && !manager.areNotificationsEnabled()) return false
            decision.next?.let { next ->
                val pending = alarmIntent(next.key)
                try {
                    if (Build.VERSION.SDK_INT < 31 || alarm.canScheduleExactAlarms()) {
                        alarm.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next.time, pending)
                    } else {
                        alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next.time, pending)
                    }
                } catch (_: SecurityException) {
                    alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next.time, pending)
                }
                state.edit().putString("armed", next.key).putLong("armedAt",next.time).apply()
            }
            decision.due?.let { delivery ->
                val due = messages.getValue(delivery.key)
                val open = Intent(context, MainActivity::class.java).setAction(OPEN)
                    .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                val tap = PendingIntent.getActivity(context, ID, open, FLAGS)
                val message = due.getString("body")
                @Suppress("DEPRECATION")
                val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, CHANNEL)
                    .setTimeoutAfter(5_400_000L) else Notification.Builder(context)
                for (minutes in listOf(15, 30, 60)) {
                    val future = now + minutes * 60_000L
                    if (quiet(future) || java.time.Instant.ofEpochMilli(future).atZone(zone).toLocalDate() != today) continue
                    val later = Intent(context, KhatmahReceiver::class.java).setAction(SNOOZE)
                        .putExtra("key", delivery.key).putExtra("minutes", minutes)
                    builder.addAction(Notification.Action.Builder(null as android.graphics.drawable.Icon?,
                        "+$minutes ${snapshot.optString("minutesLabel", "min")}", PendingIntent.getBroadcast(context, ID + minutes, later, FLAGS)).build())
                }
                manager.notify(ID, builder.setSmallIcon(R.drawable.ic_azan)
                    .setContentTitle(due.getString("title")).setContentText(message)
                    .setStyle(Notification.BigTextStyle().bigText(message))
                    .setVisibility(Notification.VISIBILITY_SECRET)
                    .setContentIntent(tap).setAutoCancel(true).build())
                state.edit().putString("last", delivery.key).putLong("lastAt", now)
                    .putString("posted", delivery.key + due.getString("title") + message).apply()
            }
            return true
        }
    }
}
