# Daily tools · internal Android preview

## What to try

| Entry point | Action | Important limit |
|---|---|---|
| Home → Azan alerts → Alarm check | Check the next saved alarm, notification channel, permission, volume, silent mode and background restrictions. Schedule or cancel the one-minute test. | The test uses the current non-Fajr selection and a separate alarm ID. The receive time confirms delivery to the receiver only. A phone can still prevent audio. |
| Alarm check → Mosque mode | Stop current Baraka30 Azan audio and pause new full calls for 30 minutes. | No system audio changes. Standard notifications and alarms in other apps remain independent. |
| Full Azan display | A brief native sky animation uses prayer-specific palettes and stops on pause. | Illustrative only. Power saver and reduced motion disable the animation. |
| Daily routines → Tahajjud reminder | Optional personal reminder from 15 to 90 minutes before calculated Fajr. | Approximate notification. This does not change Fajr or define religious rulings. Reopen weekly. |
| Azan alerts → Gentle start | Begin at one tenth of the selected volume and rise to that setting over ten seconds. | Does not raise the phone volume. |
| Prayer → Daily routines | Set personal Iqamah intervals, a Friday congregation time and an optional reminder 15 minutes beforehand. | Does not modify calculated prayer starts. Standard reminders are approximate. Reopen weekly. Check city and timetable when traveling. |
| Prayer → Dua after Azan | Open chapter 15 of the existing [OpenDua collection](ADHKAR.md). | Same source, repetitions and human recordings as the library. No new supplication was authored. |
| More → Daily routines | Opt into time-based Home shortcuts and time zone change notices. Set the locally confirmed first fasting date and optionally include day 30. | Suggestions use the selected city and are hidden in Simple Home. They are navigation aids. No ruling on the proper time to recite is implied. Same-zone travel requires manual city selection. |
| Quran → More | Resume from the most recently played verse. The mini player offers repetition, a sleep timer and an optional word timing preview. | Resume starts from the verse boundary. Page shading follows the gesture and is disabled for reduced motion. Tafsir and verse text appear in two columns on wide layouts. |
| Home screen widget picker → Baraka30 | Quick access to Prayer, Quran and Adhkar. Tap refresh to recalculate the displayed countdown from the cached schedule. | The widget uses up to 30 days of local calculations. Android can delay redraw at a prayer boundary. Check the Prayer page for the current schedule. No journal entries, reading history or coordinates are sent to the launcher. |
| More → Lock my journal | Require device authentication on opening the journal and after returning from the background. | Android 10 or later with a secure screen lock. This protects the journal UI only. Preferences, the reading archive and other screens have separate privacy boundaries. |
| More → Appearance | Choose Emerald, Desert Gold, Midnight Blue or AMOLED black. Easy reading applies a minimum text scale of 1.25 and reduces motion. | Keep system text settings when larger. Test clipping and TalkBack on a device. |

## Timing data

The [cpfair/quran-align release](https://github.com/cpfair/quran-align/releases/tag/release-2016-11-24) provides intervals for EveryAyah Alafasy 128 kbps. [The author documents the format and CC BY 4.0 license](https://github.com/cpfair/quran-align#data). The [license](https://creativecommons.org/licenses/by/4.0/) applies to the timing data. See [recitation evidence](../lib/services/RECITATION.md) for the separate audio and hash checks.

The [importer](../tool/import_word_times.py) selects Alafasy_128kbps.json from the pinned archive. It projects the data into millisecond pairs indexed by verse. It withholds records with reported errors, combined words, repetitions, gaps in the word indices or inconsistent intervals. Of 6,236 source rows, 4,589 remain candidates and 1,647 are withheld. Run `python tool/import_word_times.py` to reproduce the comparison. The compact JSON has SHA-256 `efea9e4cfd5df7aaea5fb68165d1e782be9f82e016468f05c1371912a0f642ab`.

The preview is restricted to the debug recitation path. Runtime checks require a matching token count, Arabic tokens and compatible duration. Gaps between intervals are left unhighlighted. There is no synthesized or interpolated timing. These checks cannot prove a word match. A qualified reviewer must check each eligible alignment against the precise recording and edition. Persistent audio downloads remain subject to independent rights and review records.

## Platform checks still needed

See [Android widget guidance](https://developer.android.com/develop/ui/views/appwidgets), [device authentication](https://developer.android.com/identity/sign-in/biometric-auth), [power management](https://developer.android.com/training/monitoring-device-state/doze-standby) and [Azan review](AZAN_REVIEW.md). Verify background delivery, force-stop recovery, channel changes, travel, reboot, power management, lock-screen rendering, interruption handling, countdown refresh, device authentication and credential fallback on real devices. Native tests remain deferred. The diagnostic view reports only checks available through platform APIs. Neither a passed test nor a checksum issues release approval.
