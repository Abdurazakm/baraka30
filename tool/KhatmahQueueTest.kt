package com.example.baraka30

import com.example.baraka30.KhatmahQueue.Slot

fun main() {
    val now = 1_800_000_000_000L
    fun slot(id: String, minutes: Int) = Slot(id, now + minutes * 60_000L)
    val schedule = listOf(slot("today/1", -1), slot("today/2", 5), slot("today/3", 60))
    fun checkAt(rows: List<Slot> = schedule, armed: String? = "today/1", last: String? = null,
        snooze: String? = null, delay: Int = 0, quiet: Boolean = false) =
        KhatmahQueue.choose(rows, now, armed, last, if (last != null) now-1 else 0L,
            snooze, now + delay * 60_000L, quiet)
    check(checkAt().due == schedule.first()) // delayed delivery after boot
    check(checkAt().next == schedule.last()) // no burst
    check(checkAt(armed=null).due == null) // no retroactive alert on opt-in
    check(checkAt(quiet=true).due == null)
    check(checkAt(rows=emptyList()).next == null)
    check(checkAt(rows=schedule.drop(1)).due == null) // goal completed
    check(checkAt(last="today/1").due == null)
    check(checkAt(rows=listOf(slot("today/1",-91))).due == null)
    val snooze = checkAt(snooze="today/1", delay=30, last="today/1")
    check(snooze.keepSnooze && snooze.next == slot("today/1",30) && snooze.due == null)
    check(checkAt(snooze="today/1", last="today/1").due == slot("today/1",0))
    check(!checkAt(rows=schedule.drop(1),snooze="today/1",delay=30).keepSnooze)
    check(checkAt(rows=listOf(slot("tomorrow/0",12)),last="today/1").next == null)
    println("12 reminder queue checks passed")
}