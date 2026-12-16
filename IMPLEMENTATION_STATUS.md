# Baraka30 internal preview • 15 December 2026

No phase has final publication approval. The [full plan](BARAKA30_IMPLEMENTATION_PLAN.md) remains the source of requirements. See [audit evidence](audit/README.md). Test on synthetic data only. No account, key or production content was provisioned.

| Phase | Implemented in this checkout | Still open |
|---|---|---|
| 0 | Register, registry comparisons, structural checks, quarantined readings, content hash gate, staging, coordinate bounds, all 6,236 verse locations and 240 division starts checked against metadata, independent reviewer identity checks | Independent review, native dependency audit, license evidence, reviewed byte hashes, recall and real upgrade rehearsal |
| 1 | [Redesigned themes](BARAKA30_DESIGN.md), Simple Home, five tabs, configurable Home shortcuts with reset, retained routes, skippable bilingual first-use setup, searchable city picker, offline status and stable daily checklist IDs with same-day legacy migration | Accessible layout and localization review, transactional storage migration |
| 2 | [Hafs Madani 1405](lib/widgets/madani_page.dart) with 604 offline images, single page by default, optional landscape pairs, original, warm, night and black focus modes, zoom, Android keep-awake and volume controls, verse actions and lookup by page, chapter, verse, Juz, Hizb or quarter. Temporary lookups preserve the reading marker. | Rights clearance, independent verification of page images, mappings and division marks, device and accessibility trials, additional reading modes and verse actions |
| 3 | Bundled meaning previews, notes, remote versioned commentaries including Ibn Kathir, grouped chapter downloads, related references and offline search | Authorized editions, independent content review, language coverage, rights and validation of generated cross-references |
| 4 | 132 chapters and additional readings, guided morning and evening counts, session resume, Home roll-up, audio repeats and optional sequential listening, suppression of completed daily reminders, personal routines and Tasbih | Independent review of sources, counts, occasions, Amharic editions and audio. Hardware validation and background playback |
| 5 | Offline city search, city time zones, seven methods, Asr setting, animated daylight and countdown, seven-day standard reminders, [30-day Android Azan alarms](audit/AZAN_REVIEW.md), optional lock-screen display, Qibla bearing and Android sensor preview | Independent audio review, local validation, mosque timetables, automatic travel detection, long-running renewal, Android permission policy review and physical playback, compass and alert trials |
| 6 | Study, practice and review dates, saved notes and highlights, offline search across Quran, Adhkar, downloaded commentaries and two Hadith sections | Additional approved recordings, revision reminders, audio interruption tests and large-library performance |
| 7 | Language settings, translation workbench, Ethiopian prayer clock, optional English commentary sections of Bukhari and Muslim | Full reviewed collections, lessons, Amharic and Arabic localization, teacher and pronunciation review |
| 8 | Reading plans, multiple rounds, Gregorian and Ethiopian dates, estimated Hijri dates and fasting labels | Approved events and regional announcements, full Ramadan automation and rescheduling |
| 9 | Optional journals, weekly and monthly views, Android encrypted reading-file export and restore with preview, duplicate handling and recovery | Local encrypted database, app lock, full backup, widgets, independent security review, accessibility and physical recovery trials |
| 10 | Pilgrimage counters, personal travel preparation, links to offline pilgrimage duas, SAR and ETB charity records, Nusuk reference | Reviewed rituals, Zakat methodology and verified prices, travel itineraries and approved directories |
| 11 | Optional local household and three shared group ledgers, monthly goals and no ranking | Private profile isolation, consent, vetted partners and additional languages |
| 12 | Private manual review, optional typed comparison and progressive original-word hints without recording | Teacher evaluation, consent, privacy and validation before any automatic recitation assistance |

See the [primary-source research and decision record](audit/PHASE_RESEARCH.md). Home daily selections remain withheld. The [Tasbih preview](audit/TASBIH_REVIEW.md) offers 42 imported entries from Fitrahive, eight sets, user-defined practice, a free counter, animated beads and an optional Android device voice. All phrases, counts and voice quality await independent review. The source status screen is available from Home and More. Physical-device tests are deferred at the user's request. All phases have open requirements.

## Adhkar library

The Azkar tab and route now lead to [the offline library](audit/ADHKAR.md). The checklist icon opens the existing personal routines and the bead icon opens Tasbih. Independent religious review and language validation remain open. Guided and personal records remain separate, with a shared daily completion calculation. The historical build 1010 predates this change.

## Android internal build 1010

- The debug APK SHA-256 is `eec29be7fc4773431418168c7832d75e638bf096d10b14a6aa0d00a4651a096f`. The packaged index and all 604 page hashes matched the local record. The manifest includes the TTS service query and requests no microphone permission.
- Static analysis passed. All 60 Flutter tests and ten Python checks passed. The register matched 714 items and 100 locked dependencies. Release verification stopped at missing independent reviewer keys. These results do not confer scholarly or licensing approval.
- The [Tasbih worksheet](audit/TASBIH_REVIEW.md) records the source and count checks. Device speech was mocked in tests. Pronunciation, haptics and hardware behavior remain untested.
- The Android backup exclusions are intentional for this internal preview. Uninstalling may permanently erase records. Use synthetic entries only. Manufacturer-specific transfer behavior, notification delivery and physical-device accessibility are untested.

## Testing and release boundaries

- Test main workflow with `flutter test --no-pub` and `flutter analyze --no-pub`. Use `python tool/test_phase0.py` and `python tool/phase0.py check` for local evidence. Run `python tool/phase0.py release` before distribution. The release command must fail until reviewers are independently provisioned.
- No new third-party package was downloaded for hashing. Existing locked crypto 3.0.7 became a direct dependency. Incoming HTTP data uses origin, status, length, timeout and structural checks. Adjacent temporary files protect existing data when incoming validation fails. Audio now stages a complete Surah before changing the active version. Playback uses the checked bytes. An app update can withdraw a digest. Remote recalls are still pending. All builds block unpinned audio and translation downloads, playback and legacy cache reads. The digest list is empty pending review. Bundled text is still pending review. The production release check remains mandatory.
- The Android receiver configuration adds boot restoration. Daily reminders use approximate delivery, not authoritative prayer times. Permission is requested by reminder setup or test. The app uses the current device timezone. Verify on physical devices before relying on alerts.
- Personal entries and preferences are local, without added encryption. Do not enter sensitive data during the pilot. No content was submitted to third parties for approval.

## Recovery and build checks

The [synthetic recovery rehearsal](test/upgrade_rehearsal_test.dart) rejects a replacement after its staged copy has been written. It checks the previous bytes, absence of staging debris and the restored preferences for position, goals, highlights, reading history, checklist, notes, downloads and vibration. This does not exercise a real upgrade between installed APKs.

The Android wrapper now pins the [Gradle 8.14 all-distribution SHA-256](https://services.gradle.org/distributions/gradle-8.14-all.zip.sha256) for future downloads. The existing extracted SDK lacked a ZIP for retrospective comparison. This is separate from the still-open native dependency review.

## Madani reader evidence

The [Quran for Android page provider](https://github.com/quran/quran_android/blob/main/pages/common/madani/src/main/kotlin/com/quran/labs/androidquran/pages/common/madani/MadaniPageProvider.kt) identifies the Hafs Madani 1405 edition. Its [image generator](https://github.com/quran/quran.com-images) describes how the font-based artwork is made and identifies the King Fahd Complex as owner. The images preserve the supplied edition layout. Photographic identity to a particular printed book has not been established.

The [index](assets/madani/index.json) records both archive URLs and hashes. For a reproducibility check, place the two archives and the matching [reference metadata](https://tanzil.net/res/text/metadata/quran-data.xml) under build using their original filenames. Run `python tool/import_madani.py`. It compares ordered references on every page, checks bounds and retains the PNG bytes unchanged. Run `python tool/check_madani_apk.py` after a debug build. Hashes and metadata do not certify the printed marks. Keep the preview internal pending review and distribution authorization.

## Deferred platform work

Mac-dependent iOS builds, Xcode release checks, iOS plugin review and physical iPhone notification tests are backlogged until a Mac is available. Keep the iOS release gate in place. Continue Android development and independent review meanwhile.


## Adhkar verification for Android 1012

The shared debug build has SHA-256 `0962a39a99f898b404b2516164aa3857b3b5f4e40acf123ac6adfa683770dd19`. [Package verification](tool/check_adhkar_apk.py) matched 254 Adhkar assets and 272 records. All 604 Mushaf page hashes matched. Analysis passed, as did six focused Flutter checks including rendering and app navigation, and ten Phase 0 tests. The register has 986 items and 100 locked dependencies. Publication remains blocked pending independent review. Physical-device audio, haptics, Android sharing and upgrade testing were deferred.

## Companion update · Android internal build 1013

The internal debug build is saved at `build/Baraka30-companion-1013.apk` with SHA-256 `cadab57ef9e7e2a4e08271e6c7e4041509f802b85cbeb418e4e3ffb2bd277a8f`. Use synthetic data for backup trials. See the [companion review notes](audit/COMPANION_REVIEW.md) for scope, limitations and deferred device checks.

- Analysis passed for lib and test. All 78 Flutter tests and ten Phase 0 tests passed. The register check covered 986 entries and 100 locked dependencies. The release command refused publication without distinct independently provisioned reviewer keys.
- APK inspection matched the 604 Mushaf pages and index, 254 Adhkar assets and 272 records. The [companion package check](tool/check_companion_apk.py) found the city directory, license, compass and backup components. Packaging checks do not establish hardware behavior.
- The standalone Java archive test checked randomized encryption, round trip, incorrect passphrase, tampering and truncation. Review the restore flow on test devices before entrusting personal data to the app.
- The [December 2026 comparison](audit/PRAYER_COMPARISON.md) logged 310 prayer times in Addis Ababa and Riyadh. There were 228 exact matches and 82 one-minute differences, including all 62 Dhuhr observations. No regional approval has been given. See the [individual times](audit/prayer_comparison.csv).

## Daily tools update

See the [feature guide and verification limits](audit/DAILY_TOOLS.md) for the Android alarm checks, personal routines, widget, journal lock, themes and Quran word timing preview. Read this update alongside the earlier phase table. New features remain in internal review.

The isolated source test run passed 27 tests across daily tools, Azan, appearance, recitation, prayer UI, travel sessions and app startup. The animated Azan activity compiled separately against Android API 36. The 1017 debug APK passed the daily tools and Azan package inspections. It predates the animated sky and personal pre-Fajr reminder. The 1018 packaging attempt failed during Kotlin compilation. Keep package checks separate from source test results.

The source register needs a fresh comparison because the shared checkout changed during validation. Newly added religious material, recording rights and word timing alignments still require independent review. Physical device checks remain deferred.
