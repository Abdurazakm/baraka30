package com.example.baraka30

import java.time.Instant
import java.time.ZoneId

/** Daily slots are anchored at the start of the window, in device wall time. */
internal class DhikrSchedule(val start: Int, val end: Int, val interval: Int, val zone: ZoneId,
    val pauseUntil: Long = 0, private val prayers: List<Long> = emptyList()) {
    init {
        require(start in 0..1439 && end in 0..1439 && start != end && interval in 15..1440)
    }

    private val span = (end - start + 1440) % 1440
    private fun local(time: Long) = Instant.ofEpochMilli(time).atZone(zone)

    private fun inWindow(time: Long): Boolean {
        val at = local(time)
        return (at.hour * 60 + at.minute - start + 1440) % 1440 < span
    }

    private fun prayerEnd(time: Long): Long {
        val index = prayers.binarySearch(time + 5 * 60_000L)
        val previous = if (index >= 0) index else -index - 2
        return (prayers.getOrNull(previous) ?: 0L) + 15 * 60_000L
    }

    fun active(time: Long) = time >= pauseUntil && inWindow(time) && time >= prayerEnd(time)

    /** A snooze replaces intervening reminders and keeps its phrase. */
    fun defer(requested: Long): Long {
        var time = maxOf(requested, pauseUntil)
        while (inWindow(time)) {
            val allowed = prayerEnd(time)
            if (allowed <= time) return time
            time = allowed
        }
        return next(time)
    }

    fun due(now: Long, armed: Long, fired: Long): Boolean =
        armed > 0 && armed == fired && now >= armed &&
            now - armed < interval * 60_000L && active(now) &&
            windowDate(now) == windowDate(armed)

    // A refresh can reach the worker while an inexact alarm is still batched.
    // Treat only an unedited refresh as delivery of the currently armed slot.
    fun shouldDeliver(now: Long, armed: Long, fired: Long, edited: Boolean): Boolean =
        !edited && due(now, armed, if (fired == 0L) armed else fired)

    private fun windowDate(time: Long) = local(time).toLocalDateTime().minusMinutes(start.toLong()).toLocalDate()

    fun windowEnd(time: Long): Long = windowDate(time).atStartOfDay()
        .plusMinutes((start + span).toLong()).atZone(zone).withLaterOffsetAtOverlap()
        .toInstant().toEpochMilli()

    fun next(after: Long): Long {
        var date = windowDate(maxOf(after, pauseUntil))
        while (true) {
            val anchor = date.atStartOfDay().plusMinutes(start.toLong())
            for (offset in 0 until span step interval) {
                val wall = anchor.plusMinutes(offset.toLong())
                // Skip nonexistent spring slots and use only the first fall occurrence.
                val zoned = wall.atZone(zone)
                if (zoned.toLocalDateTime() != wall) continue
                val time = zoned.toInstant().toEpochMilli()
                if (time > after && active(time)) return time
            }
            date = date.plusDays(1)
        }
    }

    companion object {
        fun recited(token: Long, posted: Long, sameDay: Boolean, previous: Int): Int? {
            if (token <= 0 || token != posted) return null
            return if (sameDay) previous + 1 else 1
        }

        /** Keep the normal rotation cursor when inserting an extra Salawat. */
        fun choose(ids: List<String>, last: String?, cursor: Int, boost: Boolean, streak: Int): Pair<Int, Int> {
            require(ids.isNotEmpty())
            val salawat = ids.indexOf("salawat")
            val next = cursor.mod(ids.size)
            if (boost && salawat >= 0 && ids.size > 1) {
                val limit = if (ids.size == 2) 2 else 1
                if (last != "salawat" || streak < limit) {
                    return salawat to if (next == salawat) next + 1 else next
                }
            }
            val index = if (ids[next] == last && ids.size > 1) (next + 1) % ids.size else next
            return index to index + 1
        }
    }
}
