# Baraka30 companion preview

This is an internal build. Content verification, rights review, accessibility testing and device trials remain open. Do not present a match from the study library as a religious ruling.

## Trying the preview

* Open Qibla and grant location access for a fresh fix, or select a city. Hold the phone flat and turn until the gold needle lines up with the marker at the top of the dial. Camera access is separate.
* Tap Prayer mat. Keep the phone parallel to the long edge of the mat and point the top of the screen toward the front of the mat. Turn them together until the indicator turns green. The phone must be flat.
* To remember a room, stay at your prayer spot and point the top of the phone at a precise fixed landmark such as the left edge of a doorway. When the reading settles, tap Save this angle. Name the room and landmark. In My rooms, stand in that same spot, aim at the landmark, hold the phone still and use the illustrated mat as a guide. The saved illustration does not rotate with you. Open a saved guide to delete it.
* On Home, scroll to Customize Home to choose sections. Daily lesson opens the word reader. To study a specific verse, long-press it in the Quran and select Word by word.
* In More, open Study assistant to find source passages. An empty result can mean that the relevant collection is unavailable offline.

## Android test build

The ARM64 Android debug build `build/Baraka30-prayer-mat-arm64-debug.apk` (version code 3023) includes the original 3D dial, room guides and prayer mat. The APK signature and archive integrity were checked. Installation and runtime on a phone remain unverified.

The focused Flutter checks cover GPS denial, compass updates, prayer schedule and reminders, language preferences, word data, study queries, calendar and navigation. The compass screenshots use simulated headings in Riyadh. To regenerate the screenshots, pass the Flutter SDK material fonts directory as `PREVIEW_FONTS` to the optional visual test. For example, on Windows with Flutter installed under C:\flutter, run

```powershell
flutter test --dart-define=PREVIEW_FONTS=C:/flutter/bin/cache/artifacts/material_fonts test/qibla_preview_test.dart test/qibla_test.dart
```

## Home and alerts

The Home card uses the selected prayer city's calendar and time zone. The labels come from the same Adhan calculation as Prayer Times. The illustrated sky changes at Fajr, sunrise, daytime, Asr, sunset and Isha. It uses a 45-minute artistic transition near the horizon. The illustration is decorative. The numeric schedule is authoritative within the app. The date in the checklist remains the phone's local calendar date.

Customize Home controls the reader, Azkar, lesson and checklist sections. Edit shortcuts changes the order and visibility of quick actions. Daily routines controls Friday and pre-Fajr reminders, travel prompts and fasting dates. Renewals run after the first frame and on returning to the foreground after six hours. A successful schedule request does not prove delivery by the operating system. Use Alarm check on a physical Android phone.

## Direction tools

Room guides save the two labels and signed turn angle in local app preferences. They do not record coordinates, images or a location history. Recordings require at least three readings during a 1.5 second hold, no 1.2 second gap, a spread of at most 3° and sensor-reported uncertainty of at most 10°. These thresholds are design choices. A stable compass can still be biased by nearby metal. Verify the direction independently and replace the guide if you change spots or the landmark moves.

The compass computes the initial bearing from true north and the great-circle distance using the Adhan Kaaba coordinates and a mean Earth radius of 6,371.0088 km. A manual city selection affects only this compass session. A north-up preview does not track phone rotation. The Android camera view uses the phone's rear optical axis and magnetic declination. It displays an approximate direction, requests camera access only on entry and saves no frames.

## Learning

The Word by word reader and daily lesson use word glosses from [SadaqaWorks, pinned revision](https://github.com/SadaqaWorks/Word-By-Word-Quran-Android/tree/b56b5fa05ea061ecea3f9058e86763b3f8601dcc). The repository license is included as assets/data/word_study_license.txt. The glosses are in English and transliterations cover whole verses. The importer checks the database digest, verse count and word positions. It does not use the morphology tables. Run python tool/import_word_study.py to regenerate assets/data/word_study.txt. An independent reviewer must check the actual glosses and distribution rights before publication.

Pronunciation uses the reader's existing audio verification. Word playback requires matching timing, word count, normalized text and duration. Whole-verse playback remains available where a word clip is unsupported. A practice date is added to the existing review queue without changing the reader's position.

The study assistant is local ranked retrieval using BM25, simple wording variants and the existing public search index. It displays source excerpts, opens the original context and never submits user questions to a server. Optional Hadith sections and Tafsir need to be downloaded before they can be searched. There is no generative model or independent scholarly approval. The source status page and the release verification requirements remain in place.

## Localization and privacy

Arabic, Afaan Oromo, Tigrinya and Somali are partial interface previews. Arabic uses right-to-left interface direction. English is retained for untranslated labels and some content. The translation workbench preserves existing review columns. The Android next prayer widget advertises both home and keyguard categories. Availability on the lock screen depends on the device's widget host. Personal records remain local. A journal screen lock controls access to the screen and does not encrypt app preferences. The existing optional encrypted export covers reading records only.

## Checks for a physical device

1. Verify city changes, elapsed night, date rollover, time zone changes, cold start and reminder delivery with the screen locked.
2. Check compass motion around true north, unreliable readings, camera denial and pause or resume. Compare a surveyed heading with the on-screen target.
3. Check cached recitation on airplane mode, audio interruption, the start and stop of word clips and the fallback when timing is unavailable.
4. Check a small screen at doubled text size, screen readers, reduced motion, language switching, Arabic layout and different local time formats.
