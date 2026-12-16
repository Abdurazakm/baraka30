# Android Azan · internal preview

## User experience and research

[Muslim Pro](https://support.muslimpro.com/help/en/articles/how-to-set-prayer-notifications-or-adhan) documents per-prayer sounds, weekdays and pre-prayer reminders. [Muslim Muna](https://www.muslimmuna.com/) emphasizes location and a choice of voices. No recordings or artwork were taken from those apps.

On first setup, Android offers full Azan for all five prayers with lock-screen display selected. iOS offers standard reminders. A valid prayer location and explicit confirmation are required. Android requests notification access first, then exact alarm access if needed for full calls. Skipping or declining these permissions leaves alerts unchanged. Existing preferences and lock-screen choices are preserved. Sunrise stays a solar event.

Use All prayers to switch modes together. The Android reminder tone applies to notification-only prayers and early reminders. Device default, soft chime, vibration and silent each use a separate notification channel. System channel overrides still apply. The chime is a pair of synthesized, decaying tones.

The primary path is Home → Azan alerts. The bell in Prayer opens the same settings. Tap a prayer for full audio, a notification or off. Use the play buttons to check volume and screen layout. Tap a recording name to select a built-in take or choose another trusted muezzin from the phone. Selecting a local file grants Android document access. Keep the file available. It stays outside the shared reading archive. The app retains the Android read grant for alarm playback. A personal file is user supplied and has no Baraka verification.

## Recording provenance

Ahmed Khalaf identifies his three original recordings under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) in the [author's statement](https://github.com/nandxorandor/Athan/blob/ad2bf1799add51cca4aaf1f123b1c212378c7786/README.md#licence). The [pinned source directory](https://github.com/nandxorandor/Athan/tree/ad2bf1799add51cca4aaf1f123b1c212378c7786/app/src/main/assets/athan) contains other files under different terms. Only the following three unmodified recordings were imported. The Android resource names differ from the upstream filenames.

| File under the pinned directory | Resource | SHA-256 |
|---|---|---|
| developer/Developer_Athan-1.mp3 | azan_first | 48ce7a63922bc666be0d4919056a31445ace775b3b7ffc4ab07325d8edf9ddb6 |
| developer/Developer_Athan-2.mp3 | azan_second | 0fb1127d6fea0d8552999c10798fd19624c0815128d49e420f650ef5bdd79acb |
| fajr/Developer_Athan-3_Fajr.mp3 | azan_dawn | 18b43fca35558ed05de0cbf8fcf468fd606e17cacb688bfed065e45787f56378 |

Two additional recordings are credited in the app under [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). Both are mono 96 kbps MP3s with a 1 dB level reduction. Hashes for all packaged audio are checked in `tool/check_azan.py`.

- `azan_madinah` uses [33937 ejaz215 call-to-prayer-from-the-prophet-s-mo](https://commons.wikimedia.org/wiki/File:33937_ejaz215_call-to-prayer-from-the-prophet-s-mo.ogg) by ejaz215, starting at 0.6 seconds. The display identifies the mosque because the caller is unnamed.
- `azan_malmo` uses [Eid al-Fitr Fajr azan at Malmö Mosque, 19 August 2012](https://commons.wikimedia.org/wiki/File:Eid_al-Fitr_Fajr_azan_at_Malmö_Mosque_-_19_August_2012.webm) by Islamic Center Malmö, muezzin Besim Azemi. Audio from the Commons 240p VP9 copy runs from 4.8 to 237 seconds with a two-second fade on the trailing room sound before the subsequent prayer.

The alternative [AlAdhan source discussion](https://community.islamic.network/d/266-permission-to-bundle-the-download-adhans-set-in-an-ad-supported-free-app) leaves copyright with the callers. Those recordings have been withheld. Independent listeners must verify all phrases, repetition, opening and ending, audio quality, attribution and Fajr-specific wording. Obtain independent rights review. No public approval is recorded.

## Delivery and controls

- The app calculates the next 30 days on device from the selected city, date, Asr and method. The first outstanding call uses an [Android exact alarm](https://developer.android.com/develop/background-work/services/alarms). A later inexact recovery alarm can advance the queue without starting late audio. Delivery depends on the OS. Opening the app and location changes renew the plan. Reopen within 30 days. Standard reminders still need weekly renewal. Check against a local timetable.
- The native receiver restores future events after reboot following unlock and after updates. It schedules the next event before starting playback. A saved GPS location with a changed device zone suspends the old native schedule. Reopen and update location when traveling. Force-stop, permission revocation, device power restrictions or removing the local file can prevent audio.
- A user-requested exact alarm can launch a [foreground service](https://developer.android.com/develop/background-work/services/fgs/restrictions-bg-start) with [media playback type](https://developer.android.com/develop/background-work/services/fgs/service-types). The app requests transient audio focus, uses the alarm stream without changing system volume, checks silent mode and Do Not Disturb, stops on focus loss and limits personal recordings to ten minutes.
- [Android full-screen intent limits](https://source.android.com/docs/core/permissions/fsi-limits) apply. When the lock-screen switch is on, saving full Azan requests any missing full-screen access. Declining switches off lock-screen display and keeps audio scheduled. Android may show a [heads-up alert](https://developer.android.com/develop/ui/views/notifications/time-sensitive) while unlocked. No overlay permission or lock bypass is used. Before distribution review the alarm use case and declarations for Google Play, including full-screen intent and foreground playback.

## Required device tests before approval

With a qualified reviewer, test normal and Fajr calls and stop actions from locked, unlocked, background, recently dismissed and battery-saver states. Test denied and revoked access, channel disabled, changed system clock, reboot, daylight-saving transition, offline mode, missing file, wired and Bluetooth disconnect, phone calls, silent, vibration, Do Not Disturb and volume zero. Check a custom file on a fresh install and after a reboot. Confirm no duplicate alert at the same instant, no surprise playback after dismissal and no private data on the screen. On a force-stopped app verify recovery on relaunch. Android 12 through the target version need device coverage. Physical tests remain deferred.
