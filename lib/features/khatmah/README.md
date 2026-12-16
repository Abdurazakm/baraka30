# Khatmah reading plan

Open **Home → Khatmah planner**. The initial plan uses 30 days, the saved
round count and equal shares. Edit the duration or choose a starting page
or Juz. After the first credit, use **New plan** to change the start and
archive the current log. Existing bookmarks and study notes are separate.

## Counting

* The first round starts on the selected page and ends at 604. Every later
  round starts at 1. An absolute ID of 605 represents page 1 of round 2.
* Each credited ID has one device-local civil date. Imported marks without
  a reliable date count toward completion only. Streaks include yesterday
  until today ends, and use the union of saved reading dates.
* Today's opening balance is unread pages plus today's credits. Divide by
  calendar days left, including today, and round up. Today's target stays
  fixed as pages are read. Tomorrow's opening balance reflects missed or
  extra reading. After the end date the full outstanding balance remains
  available. Pausing suppresses recording and alerts.
* The five shares are proportional, rounded using largest remainders.
  Credits fill blocks in prayer order. A zero share needs no reading.
* The current decoded page must stay settled in the foreground for 30
  uninterrupted seconds by default. Change **Minimum reading time per page**
  in the planner to choose 15, 30, 45, 60, 90 or 120 seconds. Changing
  pages, moving the viewport, covering the reader or leaving the app resets
  the timer. In a spread, tap the other page to start its own timer.
  Time in view cannot prove reading. Corrections are available from the
  reader menu.
* **Learn my reading pace** raises the minimum to half the median measured
  visit after at least five page samples on three dates. It respects the
  selected floor and a 120-second ceiling. **Confirm after the timer** requires
  a tap on the same page after uninterrupted dwell. Both options default off.

## Android delivery

The app uses the existing prayer engine and the device's notification
permission prompt. A city or coordinates are required for prayer alerts.
The evening check-in uses device wall time. A projection for future days
assumes no further reading and is replaced on every credit or correction.

The legacy Flutter SharedPreferences value `khatmah.v1` holds the active
plan and the projected messages together. Android reads this as
`flutter.khatmah.v1` in `FlutterSharedPreferences`. Changing the storage
backend requires migrating both the Dart store and KhatmahReceiver.

Open **Planner → Daily routines** to anchor reading to breakfast, a midday
break, finishing school or work, or bedtime. Each uses an editable local
clock time without location. Turn on the evening check-in to make a single
optional follow-up available 45 minutes later on the same date. Quiet hours,
rest days, pausing and completing the day suppress reminders.

The weekly review uses the previous seven full dates of this plan. Its
notification falls every seven days from the original start and only while
pages remain today. After three missed reading days, the default recovery
setting reduces alerts to one page suggestion daily. Scheduled rest days
do not count as misses. Resuming reading restores normal scheduling.
Daily targets and the deadline stay intact.

The receiver arms one idle-compatible alarm at a time, using exact alarm
access when already granted. Android may delay delivery. Only a currently
scheduled slot is eligible for late delivery, within 90 minutes. Ordinary
alerts are at least 20 minutes apart. Snoozing defers competing alerts.
A serial Android worker rereads the current date and slot before posting.
Long schedules are generated off the Flutter UI thread on Android.
The notification launches the app with a resume action. Flutter resolves
the first unread ID at tap time, including after a cold start.

## Verification

Run `flutter test --no-pub --no-test-assets test/accountability_test.dart test/khatmah_test.dart test/journey_test.dart`
for the focused tests. Compile `tool/KhatmahQueueTest.kt` with
`KhatmahQueue.kt` and run its main function to test Android slot selection. On Android, check notification denial, channel blocking,
a completed block, an evening deficit, and a tap with the app running and
after process death. Reboot with a pending reminder and change time zones
to check that the local evening clock and next alarm are refreshed.


## Routines and recovery

**Reading routine** offers profiles, available minutes, prayer weights, free
weekdays and presets for everyday reading, Ramadan, travel and study.
Adjusting the deadline to a suggested pace is optional. Until there are five
usable page visits on three different dates the displayed pace is a profile
estimate. The recent median uses up to 60 samples. Reading time is an
estimate of engaged screen time plus entered print minutes. A visit adds
at most 10 minutes. Listening comes from the audio player's separate daily
counter and does not add pages. Manual revision passes also stay separate.

**Adjust plan** previews an even redistribution, heavier chosen days,
a five-day catch-up, an extension at the usual pace or a reader-specified
pace. A light day changes only today's target. A zero target is a rest
day. Pause suspends credit and prompts until resumed. On resume the end
date moves by the number of paused civil days.

**My journey** separates days with reading from days when a saved target
was met. Tap a date to review or unmark a current-plan page. Previously
imported records without reliable dates cannot contribute to the calendar.
The reflection shortcut uses the existing journal lock. A new plan
archives the previous ledger locally. Personal prayer settings stay on the
device when importing an archive.

## Text reader

The default Madani scan reader retains the original 604-page layout. The
adjustable text modes use the app's existing Arabic verses and numbering.
The 610-page mode uses the page boundaries of the DigitalKhatt Indo-Pak
15-line layout, not a photographic copy or a new Arabic transcription.
The opening chapter uses the app's verse numbering. Text reflows with the
font size. For a split Madani page, all overlapping Indo-Pak pages must be
finished before the canonical page counts. A printed log uses Madani IDs.

Source for the alternate boundaries is
[DigitalKhatt](https://github.com/DigitalKhatt/digitalkhatt.org/blob/f22f364367ae1905ec72fd2554d2692a698c5271/ClientApp/src/app/services/quran_text_indopak_15.ts)
under [MIT](DigitalKhatt-LICENSE.txt). Run
`python tool/verify_folios.py build/journey-quran_text_indopak_15.ts`
with that pinned file to verify the generated boundary index. No external
requests occur during reading. All 6,236 numbered references are checked
in order against the local Madani index. Human review of typography is
still appropriate before publication.

## Device checks

Add **Baraka Khatmah** through the Android widget picker. Check day
rollover, changed cities, opening from the widget, snooze during quiet
hours, finishing a block before snooze expires and resuming at an Ayah
after process death. The widget is optional and displays the next
assignment on the home screen. Keep private reflections in the journal.
