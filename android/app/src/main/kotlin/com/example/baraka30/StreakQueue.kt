package com.example.baraka30

import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId

/** Decide from the latest saved plan only. The plan lists open dates, so a
 * completed day has no rows and nothing left to deliver. */
internal object StreakQueue {
    const val grace = 90 * 60_000L

    /** A clock time on [date], or an exact moment such as Maghrib. */
    data class Row(val key: String, val date: LocalDate, val minute: Int?, val at: Long?) {
        fun time(zone: ZoneId): Long? {
            val time = at ?: date.atTime(minute!! / 60, minute % 60).atZone(zone).toInstant().toEpochMilli()
            // A moment can fall on another date after travel.
            return time.takeIf { Instant.ofEpochMilli(it).atZone(zone).toLocalDate() == date }
        }
    }
    data class Slot(val key: String, val time: Long)
    data class Decision(val due: Slot?, val next: Slot?, val open: Boolean)

    /** [armed] is the reminder Android was asked to deliver. Others that have
     * passed were never promised, so they stay silent. */
    fun choose(rows: List<Row>, now: Long, zone: ZoneId, armed: String?, last: String?): Decision {
        val today = Instant.ofEpochMilli(now).atZone(zone).toLocalDate()
        val slots = rows.mapNotNull { row -> row.time(zone)?.let { Slot(row.key, it) } }
        val open = rows.filter { it.date == today }.map { it.key }.toSet()
        val due = slots.firstOrNull {
            it.key == armed && it.key != last && it.key in open && now - it.time in 0L..grace
        }
        val next = slots.filter { it.time > now && it.key != last }
            .minWithOrNull(compareBy<Slot> { it.time }.thenBy { it.key })
        return Decision(due, next, open.isNotEmpty())
    }

    fun midnight(now: Long, zone: ZoneId): Long =
        Instant.ofEpochMilli(now).atZone(zone).toLocalDate().plusDays(1)
            .atStartOfDay(zone).toInstant().toEpochMilli()
}
