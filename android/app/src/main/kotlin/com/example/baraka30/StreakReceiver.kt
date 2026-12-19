package com.example.baraka30

import android.app.*
import android.content.*
import android.os.Build
import org.json.JSONObject
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId

/** Optional streak reminders. Each delivery reads the saved plan again, so a
 * completed day, a restart or a new time zone never leaves an old reminder. */
class StreakReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val pending = goAsync()
        worker.execute {
            try {
                refresh(context.applicationContext, true)
            } catch (_: Exception) {
                android.util.Log.w("Baraka", "Streak reminder unavailable")
            } finally {
                pending.finish()
            }
        }
    }

    companion object {
        // Edits and broadcasts share one writer, in the order they arrive.
        private val worker = java.util.concurrent.Executors.newSingleThreadExecutor()
        private const val FIRE = "com.example.baraka30.STREAK_REMINDER"
        const val OPEN = "com.example.baraka30.OPEN_STREAK"
        private const val CHANNEL = "streak_reminders"
        private const val ID = 7700
        private const val FLAGS = PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT

        private fun state(context: Context) = context.getSharedPreferences(CHANNEL, Context.MODE_PRIVATE)
        private fun manager(context: Context) = context.getSystemService(NotificationManager::class.java)

        /** Replace the plan. The app sends this after every change. */
        fun sync(context: Context, plan: String, done: (Boolean) -> Unit) {
            val app = context.applicationContext
            worker.execute {
                done(try {
                    JSONObject(plan).getJSONArray("rows")
                    check(state(app).edit().putString("plan", plan).commit())
                    // The reader is in the app now, so nothing is delivered.
                    refresh(app, false)
                    true
                } catch (_: Exception) {
                    android.util.Log.w("Baraka", "Could not update streak reminders")
                    false
                })
            }
        }

        fun allowed(context: Context, label: String): Boolean {
            val manager = manager(context)
            prepare(manager, label)
            return manager.areNotificationsEnabled() && (Build.VERSION.SDK_INT < 26 ||
                manager.getNotificationChannel(CHANNEL).importance != NotificationManager.IMPORTANCE_NONE)
        }

        private fun prepare(manager: NotificationManager, label: String) {
            if (Build.VERSION.SDK_INT < 26) return
            manager.createNotificationChannel(NotificationChannel(CHANNEL, label,
                NotificationManager.IMPORTANCE_DEFAULT).apply {
                lockscreenVisibility = Notification.VISIBILITY_SECRET
            })
        }

        /** Where a tapped reminder leads. Each tap is used once. */
        fun launch(context: Context, intent: Intent): String? {
            if (intent.action != OPEN) return null
            intent.action = null
            // Returning from the recent apps list repeats the last intent.
            if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return null
            manager(context).cancel(ID)
            return intent.getStringExtra("to") ?: ""
        }

        private fun refresh(context: Context, deliver: Boolean) {
            val state = state(context)
            val manager = manager(context)
            val alarm = context.getSystemService(AlarmManager::class.java)
            val fire = PendingIntent.getBroadcast(context, ID,
                Intent(context, StreakReceiver::class.java).setAction(FIRE), FLAGS)
            val now = System.currentTimeMillis()
            val zone = ZoneId.systemDefault()
            val today = Instant.ofEpochMilli(now).atZone(zone).toLocalDate().toString()

            val plan = state.getString("plan", null)?.let { JSONObject(it) }
            val source = plan?.getJSONArray("rows")
            val messages = mutableMapOf<String, String>()
            val rows = (0 until (source?.length() ?: 0)).map { i ->
                val row = source!!.getJSONObject(i)
                val key = row.getString("key")
                messages[key] = row.getString("body")
                StreakQueue.Row(key, LocalDate.parse(row.getString("date")),
                    if (row.has("minute")) row.getInt("minute") else null,
                    if (row.has("at")) row.getLong("at") else null)
            }
            val choice = StreakQueue.choose(rows, now, zone,
                if (deliver) state.getString("armed", null) else null, state.getString("last", null))

            val editor = state.edit().remove("armed")
            alarm.cancel(fire)
            if (!choice.open || state.getString("posted", null) != today) {
                manager.cancel(ID)
                editor.remove("posted")
            }
            choice.next?.let { next ->
                try {
                    if (Build.VERSION.SDK_INT < 31 || alarm.canScheduleExactAlarms()) {
                        alarm.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next.time, fire)
                    } else {
                        alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next.time, fire)
                    }
                } catch (_: SecurityException) {
                    alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next.time, fire)
                }
                editor.putString("armed", next.key)
            }
            val due = choice.due
            if (due != null && allowed(context, plan!!.getString("channel"))) {
                manager.notify(ID, notification(context, plan, messages.getValue(due.key),
                    StreakQueue.midnight(now, zone) - now))
                editor.putString("last", due.key).putString("posted", today)
            }
            editor.apply()
        }

        private fun notification(context: Context, plan: JSONObject, message: String, left: Long): Notification {
            fun open(code: Int, to: String) = PendingIntent.getActivity(context, ID + code,
                Intent(context, MainActivity::class.java).setAction(OPEN).putExtra("to", to)
                    .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP), FLAGS)
            @Suppress("DEPRECATION")
            val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, CHANNEL)
                .setTimeoutAfter(left) else Notification.Builder(context)
            for ((code, to) in listOf(1 to "quran", 2 to "adhkar")) {
                builder.addAction(Notification.Action.Builder(null as android.graphics.drawable.Icon?,
                    plan.getString(to), open(code, to)).build())
            }
            return builder.setSmallIcon(R.drawable.ic_azan)
                .setContentTitle("Baraka").setContentText(message)
                .setStyle(Notification.BigTextStyle().bigText(message))
                .setVisibility(Notification.VISIBILITY_SECRET)
                .setContentIntent(open(0, "")).setAutoCancel(true).build()
        }
    }
}
