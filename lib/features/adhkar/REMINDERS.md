# Perpetual Dhikr on Android

Open **Daily reminders → Perpetual Dhikr → Phrases, timing & delivery**. New Android setups preselect Perpetual Dhikr. Saving requires notification permission. Skip leaves it unscheduled, and prior opt-outs survive updates. Settings can be changed before granting notification permission. The default is hourly from 07:00 until 22:00 on the device clock. The first eligible slot is the start time, and the end time is excluded. An earlier end time means the following day. Custom intervals accept 15–1440 minutes.

## Quick actions

- Tap a reminder or Tasbih for a counter with the same phrase. Opening it or playing audio never adds a count. Recited +1 on the card counts it once. Each intentional tap inside the counter counts once.
- Later opens 10, 30 and 60 minute snooze choices. The same phrase replaces intervening alerts until the snooze ends. Quiet hours and prayer pauses still apply.
- The settings page shows the next Android alarm and anticipated phrase. Delivery is inexact and can be skipped or change at a Friday boundary. Pause for one hour, until the next calculated Maghrib or until local midnight. Resume clears the pause and returns to the normal schedule.
- Test notification uses a distinct notification ID and the previewed phrase, including when the switch is off. It requests notification permission and sends immediately. It leaves the regular rotation intact.

## Personalization

Gentle beginning, Daily consistency and Frequent remembrance apply 180, 60 and 30 minute intervals. Friday Salawat keeps the interval and adds Salawat to the rotation. Personal opens the interval editor. Add and manage multiple phrases under Library & favorites. Saved phrases migrate from the original single-entry setting. Favorites can be selected as a group.

Each built-in phrase includes a short meaning in English, Arabic, Amharic, Afaan Oromoo, Tigrinya and Somali. These are draft meanings. Independent linguistic and religious review is pending. The Listen button in Quick Tasbih plays a matching local recording by Muhammad Jumah for [OpenDua](https://opendua.org), Ihsan Labs at the Human Development Fund, under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The test checks normalized Arabic against the v0.0.5 catalogue and playback checks each unmodified audio file against its v0.0.3 SHA-256 digest. User entries have no automatic recording, meaning or virtue attribution.

## Focus, privacy and reflection

Quiet around prayers is optional. It skips slots from five minutes before each calculated obligatory prayer until fifteen minutes after, using 370 days of projected times refreshed with the schedule. Without a prayer location the prayer buffer and Friday boost are unavailable. Reading focus skips alerts while a Quran or Adhkar reader is visible in Baraka. Leaving the app clears foreground focus.

Add **Baraka · Quick Dhikr** through the Android widget picker. The widget rotates on Android's update cycle and offers Next, +1 and tap-to-open. The notification switch can stay off. Personal content is hidden from the widget and the lock screen by default, with independent settings for each.

Weekly reflection shows the current local day and six preceding days. Android stores counts by phrase ID for reminders, Quick Tasbih and the widget, independent of guided sets. Older buckets are discarded when the next entry is recorded. The previous daily tally is preserved without assigning it to a guessed phrase.

## Delivery

**Recite each Dhikr** is preselected in new Android setups. An upgrade preserves existing sound choices. It switches delivery to the pop-up banner and uses the recording for the phrase actually chosen at delivery, including snoozes and test notifications. Android 8 and later use a separate high-importance channel per built-in recording. Older releases set the sound on the notification. The nine `res/raw/dhikr_*.mp3` files are unmodified copies of the credited Quick Tasbih recordings. Tests compare their bytes with the verified source files. Personal phrases use the regular notification sound. Switching to vibration or silent turns off recitation.

With the screen locked, Android can show the notification card and play the recording. A floating banner is for an unlocked screen. The app does not wake the display or bypass notification volume, Do Not Disturb or channel settings. To turn off all reminders, disable **Send reminders**.

The existing NotificationService serializes edits, requests permission through flutter_local_notifications and creates a separate Android channel for each delivery style. Android can override channel choices. The selected prayer city and timezone determine Friday Maghrib boundaries. The active hours and daily tally follow the device clock.

DhikrReceiver uses one AlarmManager alarm, exact when authorized and inexact otherwise, so it can check quiet hours at delivery, skip stale alerts and keep rotating without a periodic worker or a running Flutter engine. The receiver also handles restart, package update and changes to the device clock or time zone. Notification ID 4810 replaces the previous card. Recited +1 consumes a unique token and updates a daily tally independent of guided Tasbih sets. The tally appears in Daily reminders and Tasbih counter settings.

A single shared preference holds the settings and card content. Android owns the cursor, outstanding action tokens and counts separately. A personal phrase stays on the device. Android visibility and channel settings can further restrict lock-screen content.

Friday boost gives Salawat more turns at the existing frequency. It requires a selected prayer location and Salawat. The app projects 54 weeks of Thursday and Friday Maghrib instants with Baraka’s prayer method and refreshes them with the daily reminders, prayer settings and language. If no applicable pair of Maghribs is available, ordinary rotation continues. A single selected phrase always repeats.

## Reference notes

The notes summarize the reports. The short Salawat is a supplication, and the hadith citation concerns its virtue. The timing and rotation settings are product choices.

- [Continual remembrance, Tirmidhi 3375](https://sunnah.com/tirmidhi:3375)
- [Sending blessings, Muslim 408](https://sunnah.com/muslim:408) and [Friday encouragement, Abu Dawud 1047](https://sunnah.com/abudawud:1047)
- [Seeking forgiveness, Bukhari 6307](https://sunnah.com/bukhari:6307)
- [Four beloved expressions, Muslim 2137a](https://sunnah.com/muslim:2137a)
- [Praise morning and evening, Muslim 2692](https://sunnah.com/muslim:2692)
- [Two phrases, Bukhari 6406](https://sunnah.com/bukhari:6406)
- [Hawqalah, Bukhari 6384](https://sunnah.com/bukhari:6384)

## Verification

Run `flutter test test/perpetual_dhikr_test.dart test/tasbih_test.dart test/adhkar_practice_test.dart`. Compile `DhikrSchedule.kt` alongside `tool/DhikrScheduleTest.kt` with the Kotlin JVM compiler to exercise slot boundaries, clock changes, rotation and counting.

On a device, set an upcoming start time and an end within the next hour. Confirm one card appears with the app closed, expand it and press Recited +1. Check the tally and make sure guided progress is unchanged. Repeat after reboot, change the phone time zone, try each channel, and verify that turning off the switch dismisses the card. Test late delivery across the end of the active window with Android battery saving enabled.
