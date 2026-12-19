package com.example.baraka30

import com.example.baraka30.StreakQueue.Row
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.ZoneId

fun main() {
    val zone = ZoneId.of("Africa/Addis_Ababa")
    val today = LocalDate.of(2026, 6, 10)
    fun at(text: String, z: ZoneId = zone) =
        LocalDateTime.parse(text).atZone(z).toInstant().toEpochMilli()
    fun row(date: LocalDate, name: String, minute: Int) = Row("$date/$name", date, minute, null)
    val rows = listOf(
        row(today, "morning", 8 * 60),
        Row("$today/maghrib", today, null, at("2026-06-10T19:05")),
        row(today, "night", 21 * 60 + 30),
        row(today.plusDays(1), "morning", 8 * 60),
    )
    fun choose(time: String, armed: String? = null, last: String? = null,
        plan: List<Row> = rows, z: ZoneId = zone) =
        StreakQueue.choose(plan, at(time, z), z, armed, last)
    val morning = "$today/morning"
    val night = "$today/night"

    // On time, then the next one.
    check(choose("2026-06-10T08:00", morning).due?.key == morning)
    check(choose("2026-06-10T08:00", morning).next?.key == "$today/maghrib")
    // Completed: the plan has no rows left for today.
    val complete = rows.filter { it.date != today }
    check(choose("2026-06-10T21:30", night, plan = complete).due == null)
    check(!choose("2026-06-10T21:30", night, plan = complete).open)
    check(choose("2026-06-10T21:30", night, plan = complete).next?.key == "${today.plusDays(1)}/morning")
    // The phone was off. A little late is fine, hours late or tomorrow is not.
    check(choose("2026-06-10T09:29", morning).due?.key == morning)
    check(choose("2026-06-10T09:31", morning).due == null)
    check(choose("2026-06-11T07:00", night).due == null)
    val late = listOf(row(today, "night", 23 * 60 + 50), row(today.plusDays(1), "night", 23 * 60 + 50))
    check(choose("2026-06-10T23:55", night, plan = late).due?.key == night)
    check(choose("2026-06-11T00:05", night, plan = late).due == null)
    // Never promised, already shown, or turned off.
    check(choose("2026-06-10T08:10").due == null)
    check(choose("2026-06-10T08:10", morning, last = morning).due == null)
    check(choose("2026-06-10T08:00", morning, plan = emptyList()) == StreakQueue.Decision(null, null, false))
    // Clock times follow the phone. A moment that is now another date is dropped.
    val tokyo = ZoneId.of("Asia/Tokyo")
    check(choose("2026-06-10T08:00", morning, z = tokyo).due?.key == morning)
    check(rows[1].time(tokyo) == null)
    // A skipped hour moves the reminder, never the date.
    val spring = LocalDate.of(2026, 3, 29)
    val berlin = ZoneId.of("Europe/Berlin")
    check(row(spring, "night", 150).time(berlin) == at("2026-03-29T03:30", berlin))
    check(StreakQueue.midnight(at("2026-06-10T21:30"), zone) == at("2026-06-11T00:00"))
    check(StreakQueue.midnight(at("2026-03-29T01:00", berlin), berlin) == at("2026-03-30T00:00", berlin))
    println("18 streak reminder checks passed")
}
