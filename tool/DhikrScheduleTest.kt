package com.example.baraka30

import java.time.ZoneId
import java.time.ZonedDateTime

fun main() {
    val riyadh = ZoneId.of("Asia/Riyadh")
    fun at(clock: String, day: Int = 17) =
        ZonedDateTime.parse("2026-12-$day" + "T$clock:00+03:00").toInstant().toEpochMilli()
    val daily = DhikrSchedule(420, 1320, 30, riyadh)
    check(daily.next(at("06:59")) == at("07:00"))
    check(daily.next(at("07:00")) == at("07:30"))
    check(daily.next(at("21:30")) == at("07:00", 18))
    check(daily.due(at("21:59"), at("21:30"), at("21:30")))
    check(!daily.due(at("22:00"), at("21:30"), at("21:30")))
    check(!daily.due(at("08:05"), at("07:30"), at("07:30")))
    check(!daily.due(at("07:35"), at("07:30"), at("07:00")))
    check(!daily.due(at("07:30"), at("07:30"), 0))
    check(daily.shouldDeliver(at("07:35"), at("07:30"), 0, false))
    check(!daily.shouldDeliver(at("07:35"), at("07:30"), 0, true))
    check(!daily.shouldDeliver(at("07:35"), at("07:30"), at("07:00"), false))
    check(!daily.shouldDeliver(at("07:35"), daily.next(at("07:35")), at("07:30"), false))
    check(!daily.shouldDeliver(at("08:05"), at("07:30"), 0, false))
    val protected = DhikrSchedule(420, 1320, 30, riyadh, at("09:25"), listOf(at("12:05")))
    check(protected.next(at("07:01")) == at("09:30"))
    check(!protected.active(at("12:00")))
    check(protected.next(at("11:35")) == at("12:30"))
    check(protected.defer(at("12:02")) == at("12:20"))
    check(protected.defer(at("22:10")) == at("07:00",18))
    check(!protected.due(at("12:01"), at("11:55"), at("11:55")))
    val night = DhikrSchedule(1320, 150, 45, riyadh)
    check(night.next(at("23:55")) == at("00:15", 18))
    check(night.windowEnd(at("23:55")) == at("02:30", 18))
    check(night.windowEnd(at("00:15")) == at("02:30"))
    check(daily.windowEnd(at("21:59")) == at("22:00"))
    check(night.next(at("01:45")) == at("22:00"))
    check(night.due(at("00:20"), at("00:15"), at("00:15")))
    check(!night.active(at("02:30")))
    val once = DhikrSchedule(420, 480, 1440, riyadh)
    check(!once.due(at("07:00", 18), at("07:05"), at("07:05")))
    val dst = DhikrSchedule(60, 240, 30, ZoneId.of("America/New_York"))
    fun ny(value: String) = ZonedDateTime.parse("2026-$value").toInstant().toEpochMilli()
    check(dst.next(ny("03-08T01:30-05:00")) == ny("03-08T03:00-04:00"))
    check(dst.next(ny("11-01T01:30-04:00")) == ny("11-01T02:00-05:00"))
    fun rotation(ids: List<String>, boost: Boolean): List<String> {
        var last: String? = null
        var cursor = 0
        var streak = 0
        return List(12) {
            val (index, next) = DhikrSchedule.choose(ids, last, cursor, boost, streak)
            last = ids[index]
            streak = if (last == "salawat") streak + 1 else 0
            cursor = next
            ids[index]
        }
    }
    val ids = listOf("salawat", "glory", "praise", "personal")
    check(rotation(ids, false) == ids + ids + ids)
    val boosted = rotation(ids, true)
    check(boosted.count { it == "salawat" } == 6)
    check(boosted.toSet() == ids.toSet())
    check(boosted.zipWithNext().none { it.first == it.second })
    check(rotation(ids.take(2), true).count { it == "salawat" } == 8)
    check("salawat" !in rotation(ids.drop(1), true))
    check(rotation(listOf("personal"), true).all { it == "personal" })
    check(DhikrSchedule.recited(100, 100, true, 8) == 9)
    check(DhikrSchedule.recited(100, 100, false, 8) == 1)
    check(DhikrSchedule.recited(100, 0, true, 9) == null)
    check(DhikrSchedule.recited(100, 101, true, 9) == null)
    println("Dhikr schedule, delivery and rotation checks passed")
}
