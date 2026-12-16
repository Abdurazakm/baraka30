package com.example.baraka30

/** Select from the latest snapshot only. Persist identities, never a stored
 * notification body to replay. A snooze defers other reminders as well. */
internal object KhatmahQueue {
    const val grace = 90 * 60_000L
    const val spacing = 20 * 60_000L
    data class Slot(val key: String, val time: Long)
    data class Decision(val due: Slot?, val next: Slot?, val keepSnooze: Boolean)

    fun choose(
        rows: List<Slot>, now: Long, armed: String?, last: String?, lastAt: Long,
        snooze: String?, until: Long, quietNow: Boolean
    ): Decision {
        val later = rows.firstOrNull { it.key == snooze }?.copy(time = until)
        // An explicit snooze may be shorter than the regular spacing.
        if (later != null && until > now) return Decision(null, later, true)
        val due = if (quietNow) null else if (later != null && now - until in 0L..grace) later
        else rows.firstOrNull { it.key == armed && it.key != last &&
            now - it.time in 0L..grace && now - lastAt >= spacing }
        val earliest = maxOf(now + 1, (if (due == null) lastAt else now) + spacing)
        val next = rows.asSequence().filter { it.time >= earliest &&
            it.key != due?.key && it.key != last && it.key != snooze }
            .minWithOrNull(compareBy<Slot> { it.time }.thenBy { it.key })
        return Decision(due, next, false)
    }
}
