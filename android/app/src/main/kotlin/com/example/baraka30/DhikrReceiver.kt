package com.example.baraka30

import android.app.*
import android.content.*
import android.media.AudioAttributes
import android.net.Uri
import android.os.Build
import java.time.LocalDate
import java.time.ZoneId
import java.util.concurrent.Executors
import org.json.JSONObject

/** One inexact alarm. Recheck quiet hours and the current card at delivery,
 * including when the app is closed or Android has batched several wakeups. */
class DhikrReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val pending = goAsync()
        worker.execute {
            try {
                val app = context.applicationContext
                when (intent.action) {
                    RECITE -> recite(app, intent.getLongExtra("token", 0))
                    DhikrWidget.NEXT -> DhikrWidget.render(app, advance = true)
                    DhikrWidget.ADD -> {
                        val id = intent.getStringExtra("id")
                        if (!id.isNullOrBlank() && state(app).getString("widgetId", null) == id) record(app, id)
                    }
                    else -> refresh(app, intent.getLongExtra("at", 0), edited = false)
                }
            } catch (_: Exception) {
                android.util.Log.w("Baraka", "Unable to update dhikr reminder")
            } finally {
                pending.finish()
            }
        }
    }

    companion object {
        private const val ID = 4810
        private const val FIRE = "com.example.baraka30.DHIKR_FIRE"
        private const val RECITE = "com.example.baraka30.DHIKR_RECITED"
        private const val FLAGS = PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        private val worker = Executors.newSingleThreadExecutor()
        // In-memory only. A closed process or a backgrounded reader cannot block delivery.
        @Volatile var foreground = false
        @Volatile var reading = false

        fun state(context: Context): SharedPreferences = context.getSharedPreferences("dhikr_delivery", 0)

        fun today(context: Context): Int {
            val prefs = state(context)
            return if (prefs.getString("day", null) == LocalDate.now().toString())
                prefs.getInt("count", 0) else 0
        }

        fun sync(context: Context, edited: Boolean, done: (Boolean) -> Unit) {
            val app = context.applicationContext
            worker.execute {
                done(try {
                    refresh(app, 0, edited)
                } catch (_: Exception) {
                    false
                })
            }
        }

        const val OPEN = "com.example.baraka30.DHIKR_OPEN"
        const val LATER = "com.example.baraka30.DHIKR_LATER"
        private const val TEST = 4811

        fun plan(context: Context) = context.getSharedPreferences("FlutterSharedPreferences", 0)
            .getString("flutter.dhikr.reminders.v1", null)?.let { JSONObject(it) }

        private fun schedule(plan: JSONObject): DhikrSchedule {
            val prayers = plan.optJSONArray("prayers")
            return DhikrSchedule(plan.getInt("start"), plan.getInt("end"), plan.getInt("interval"),
                ZoneId.systemDefault(), plan.optLong("pauseUntil"),
                if (prayers == null) emptyList() else List(prayers.length()) { prayers.getLong(it) })
        }

        private fun allowed(context: Context, plan: JSONObject): Boolean {
            val manager = context.getSystemService(NotificationManager::class.java)
            return (Build.VERSION.SDK_INT < 24 || manager.areNotificationsEnabled()) &&
                (Build.VERSION.SDK_INT < 26 || (manager.getNotificationChannel(plan.getString("channel"))
                    ?.importance ?: 0) != NotificationManager.IMPORTANCE_NONE)
        }

        // An exported activity can receive arbitrary intents. Resolve only a live,
        // opaque token and never render phrase text from the incoming intent.
        fun launch(context: Context, intent: Intent): Map<String,Any>? {
            val later = intent.action == LATER
            if (!later && intent.action != OPEN) return null
            intent.action = null
            val token = intent.getLongExtra("token", 0L)
            val prefs = state(context)
            val key = when (token) {
                prefs.getLong("test", 0L) -> "test"
                prefs.getLong("widget", 0L) -> "widget"
                else -> "posted"
            }
            if (token == 0L || token != prefs.getLong(key, 0L)) return null
            val id = prefs.getString(key + "Id", null) ?: return null
            return mapOf("id" to id, "token" to token, "later" to (later && key == "posted"))
        }

        fun command(context: Context, method: String, args: Map<*, *>?, done: (Any?) -> Unit) {
            val app = context.applicationContext
            worker.execute {
                val value = try {
                    val prefs = state(app)
                    val id = args?.get("id") as? String ?: ""
                    val token = (args?.get("token") as? Number)?.toLong() ?: 0L
                    when (method) {
                        "week" -> week(prefs, LocalDate.now())
                        "status" -> mapOf("at" to prefs.getLong("armed", 0),
                            "id" to prefs.getString("nextId", null),
                            "snoozed" to prefs.contains("snooze"))
                        "test" -> {
                            val snapshot = JSONObject(args?.get("plan") as String)
                            val cards = cards(snapshot)
                            allowed(app, snapshot) &&
                                post(app, snapshot, cards.first { it.getString("id") == id }, 120_000, true)
                        }
                        "snooze" -> {
                            val minutes = args?.get("minutes") as? Int ?: 0
                            val snapshot = plan(app)
                            if (minutes !in listOf(10, 30, 60) || snapshot?.optBoolean("enabled") != true ||
                                token == 0L || prefs.getLong("posted", 0) != token ||
                                id != prefs.getString("postedId", null)) false
                            else {
                                val target = schedule(snapshot).defer(System.currentTimeMillis() + minutes * 60_000L)
                                prefs.edit().putLong("snooze", target).putString("snoozeId", id).apply()
                                if (refresh(app, 0, false)) {
                                    dismiss(app, "posted")
                                    true
                                } else false
                            }
                        }
                        "add" -> {
                            require(id.isNotBlank())
                            val count = record(app, id)
                            if (token != 0L) {
                                for (key in listOf("posted", "test")) {
                                    if (prefs.getLong(key, 0) == token) dismiss(app, key)
                                }
                            }
                            count
                        }
                        else -> null
                    }
                } catch (_: Exception) { null }
                done(value)
            }
        }

        private fun dismiss(context: Context, key: String) {
            state(context).edit().remove(key).remove(key + "Id").apply()
            context.getSystemService(NotificationManager::class.java).cancel(if (key == "test") TEST else ID)
        }

        // Only seven day buckets, keyed by opaque phrase ID. No text or timestamps.
        private fun week(prefs: SharedPreferences, today: LocalDate): Map<String, Map<String,Int>> {
            return (6 downTo 0).associate { offset ->
                val date = today.minusDays(offset.toLong()).toString()
                val values = JSONObject(prefs.getString("day.$date", "{}")!!)
                date to values.keys().asSequence().associateWith { values.getInt(it) }
            }
        }

        private fun record(context: Context, id: String, consume: String? = null): Int {
            val prefs = state(context)
            val date = LocalDate.now()
            val day = date.toString()
            val previous = if (prefs.getString("day", null) == day) prefs.getInt("count", 0) else 0
            val count = previous + 1
            val edit = prefs.edit().putString("day", day).putInt("count", count)
            val values = JSONObject(prefs.getString("day.$day", "{}")!!)
            // A pre-upgrade daily count has no phrase attribution.
            if (values.length() == 0 && previous > 0) values.put("prior", previous)
            values.put(id, values.optInt(id) + 1)
            edit.putString("day.$day", values.toString())
            val oldest = date.minusDays(6).toString()
            for (key in prefs.all.keys) {
                if (key.startsWith("day.") && key.removePrefix("day.") !in oldest..day) edit.remove(key)
            }
            if (consume != null) edit.remove(consume)
            check(edit.commit())
            runCatching { DhikrWidget.render(context) }
            return count
        }

        private fun recite(context: Context, token: Long) {
            val prefs = state(context)
            val key = if (token == prefs.getLong("test", 0)) "test" else "posted"
            if (token == 0L || prefs.getLong(key, 0) != token) return
            val id = prefs.getString(key + "Id", null) ?: return
            record(context, id, key)
            dismiss(context, key)
        }

        fun cards(plan: JSONObject): List<JSONObject> {
            val array = plan.getJSONArray("cards")
            return List(array.length()) { array.getJSONObject(it) }
        }

        private fun refresh(context: Context, fired: Long, edited: Boolean): Boolean {
            val prefs = state(context)
            val armed = prefs.getLong("armed", 0)
            if (fired != 0L && fired != armed) return true
            val plan = plan(context)
            runCatching { DhikrWidget.render(context) }
            val alarm = context.getSystemService(AlarmManager::class.java)
            fun pending(at: Long) = PendingIntent.getBroadcast(context, ID,
                Intent(context, DhikrReceiver::class.java).setAction(FIRE).putExtra("at", at), FLAGS)
            val disabled = plan == null || !plan.optBoolean("enabled")
            if (edited || disabled) {
                dismiss(context, "posted")
                dismiss(context, "test")
                prefs.edit().remove("snooze").remove("snoozeId").apply()
            }
            if (disabled || !allowed(context, plan)) {
                alarm.cancel(pending(0))
                prefs.edit().remove("armed").remove("nextId").apply()
                return disabled
            }
            val schedule = schedule(plan)
            val now = System.currentTimeMillis()
            if (!schedule.active(now)) dismiss(context, "posted")
            val cards = cards(plan)
            val ids = cards.map { it.getString("id") }
            val windows = plan.getJSONArray("windows")
            var last = prefs.getString("last", null)
            var cursor = prefs.getInt("cursor", 0)
            var streak = prefs.getInt("streak", 0)
            var lastAt = prefs.getLong("lastAt", 0).coerceAtMost(now)
            var snooze = prefs.getLong("snooze", 0)
            val snoozeIndex = ids.indexOf(prefs.getString("snoozeId", null).orEmpty())
            if (snoozeIndex < 0) snooze = 0
            fun boost(at: Long) = plan.optBoolean("friday") && (0 until windows.length()).any {
                val range = windows.getJSONArray(it)
                at in range.getLong(0) until range.getLong(1)
            }
            fun choose(at: Long) = if (snooze > 0) snoozeIndex to cursor
                else DhikrSchedule.choose(ids, last, cursor, boost(at), streak)

            var delivery: JSONObject? = null
            val focused = foreground && reading && plan.optBoolean("focus", true)
            if (!focused && schedule.shouldDeliver(now, armed, fired, edited) && now >= snooze) {
                val (index, nextCursor) = choose(now)
                delivery = cards[index]
                last = ids[index]
                cursor = nextCursor
                lastAt = now
                if (snooze == 0L) streak = if (boost(now) && last == "salawat") streak + 1 else 0
                snooze = 0
            }
            if (snooze > 0L) {
                snooze = if (snooze <= now && schedule.active(now)) 0 else schedule.defer(maxOf(now, snooze))
            }
            val next = if (snooze > 0) snooze else
                schedule.next(maxOf(now, lastAt + schedule.interval * 30_000L - 1))
            val operation = pending(next)
            // Reuse access already granted for Azan. Dhikr never asks for
            // exact-alarm access and remains available without it.
            if (Build.VERSION.SDK_INT < 31 || alarm.canScheduleExactAlarms()) {
                try {
                    alarm.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next, operation)
                } catch (_: SecurityException) {
                    alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next, operation)
                }
            } else {
                alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next, operation)
            }
            val edit = prefs.edit().putLong("armed", next).putString("nextId", ids[choose(next).first])
            if (snooze > 0L) edit.putLong("snooze", snooze)
            else edit.remove("snooze").remove("snoozeId")
            if (delivery != null) {
                edit.putLong("lastAt", now).putString("last", last)
                    .putInt("cursor", cursor).putInt("streak", streak)
            }
            // A failed notification must not invalidate the next alarm.
            check(edit.commit())
            if (delivery != null) post(context, plan, delivery, minOf(next, schedule.windowEnd(now)) - now, false)
            return true
        }

        // Android keeps a channel's sound after its first creation. Use a
        // stable, named resource for each built-in phrase, even across updates.
        private val recordings = setOf("salawat", "repent", "glory", "praise", "tahlil",
            "greater", "thanks", "hawqalah", "pair")

        private fun post(context: Context, plan: JSONObject, card: JSONObject, timeout: Long, test: Boolean): Boolean {
            val manager = context.getSystemService(NotificationManager::class.java)
            val phraseId = card.getString("id")
            val style = plan.getString("delivery")
            val recite = style == "banner" && plan.optBoolean("recite") && phraseId in recordings
            val channel = if (recite) "baraka_dhikr_voice_$phraseId" else plan.getString("channel")
            val sound = if (recite)
                Uri.parse("android.resource://${context.packageName}/raw/dhikr_$phraseId") else null
            val attributes = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_NOTIFICATION_EVENT)
                .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH).build()
            if (Build.VERSION.SDK_INT >= 26 && sound != null) {
                if (manager.getNotificationChannel(channel) == null) {
                    manager.createNotificationChannel(NotificationChannel(channel,
                        "Dhikr · ${card.getString("latin")}", NotificationManager.IMPORTANCE_HIGH).apply {
                        setSound(sound, attributes)
                        setShowBadge(false)
                        enableVibration(false)
                    })
                }
                if (manager.getNotificationChannel(channel)?.importance == NotificationManager.IMPORTANCE_NONE) {
                    return false
                }
            }
            val notificationId = if (test) TEST else ID
            val key = if (test) "test" else "posted"
            val token = java.util.UUID.randomUUID().mostSignificantBits and Long.MAX_VALUE
            val personal = phraseId.startsWith("personal")
            val text = card.getString("text")
            val body = if (personal) text else card.getString("latin")
            val expanded = listOf(text, card.getString("latin"), card.optString("meaning"), card.getString("note"))
                .filter { it.isNotBlank() }.joinToString("\n")
            fun open(action: String) = PendingIntent.getActivity(context, notificationId,
                Intent(context, MainActivity::class.java).setAction(action).putExtra("token", token)
                    .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP), FLAGS)
            val action = Intent(context, DhikrReceiver::class.java).setAction(RECITE)
                .setData(android.net.Uri.parse("baraka:dhikr/$token")).putExtra("token", token)
            val count = PendingIntent.getBroadcast(context, notificationId, action,
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_ONE_SHOT)
            @Suppress("DEPRECATION")
            val builder = if (Build.VERSION.SDK_INT >= 26)
                Notification.Builder(context, channel).setTimeoutAfter(timeout)
            else Notification.Builder(context).apply {
                when (style) {
                    "banner" -> {
                        setPriority(Notification.PRIORITY_HIGH)
                        if (sound != null) setSound(sound, attributes)
                        else setDefaults(Notification.DEFAULT_SOUND)
                    }
                    "vibration" -> setVibrate(longArrayOf(0, 90))
                    else -> setPriority(Notification.PRIORITY_LOW)
                }
            }
            fun button(title: String, tap: PendingIntent) = Notification.Action.Builder(
                null as android.graphics.drawable.Icon?, title, tap).build()
            val tap = open(OPEN)
            builder.addAction(button(plan.getString("action"), count))
                .addAction(button("Tasbih", tap))
            if (!test) builder.addAction(button("Later", open(LATER)))
            val notification = builder.setSmallIcon(R.drawable.ic_azan)
                .setCategory(Notification.CATEGORY_REMINDER)
                .setContentTitle(if (personal) "Baraka" else text)
                .setContentText(body)
                .setStyle(Notification.BigTextStyle().setBigContentTitle("Baraka").bigText(expanded))
                .setVisibility(when {
                    personal && plan.optBoolean("hidePersonal", true) -> Notification.VISIBILITY_SECRET
                    recite || style == "silent" -> Notification.VISIBILITY_PUBLIC
                    else -> Notification.VISIBILITY_PRIVATE
                })
                .setContentIntent(tap).setAutoCancel(true).build()
            manager.notify(notificationId, notification)
            state(context).edit().putLong(key, token).putString(key + "Id", card.getString("id")).apply()
            return true
        }
    }
}
