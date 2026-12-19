# Android testing and release runbook

[Handbook](README.md) · [Security and Play checklist](SECURITY_AND_PLAY_STORE_COMPLIANCE.md) · [Storage](DATA_MODELS_AND_STORAGE.md) · [Source continuity](EXTERNAL_SOURCES_AND_RESILIENCE.md)

> **Actionable Findings & Recommendations**
>
> **Release blocked.** Start with the failures below. Keep existing gates enabled. A successful Flutter test run does not validate the signer, native alarm delivery, third-party permissions or religious content. The QA flavor is a local test build. No production build was submitted.

## Local QA build

The Android [product flavors](https://docs.flutter.dev/deployment/flavors) separate QA data from production. The `qaRelease` variant uses AOT, R8, resource shrinking and the local Android debug certificate. Its launcher label is **Baraka Test**, ID `app.baraka30.worship.qa`, version `1.0.1-qa` (1009). It permits the internal recitation preview catalog. Check production audio restrictions separately. The proposed production ID is `app.baraka30.worship`. Confirm it with the publisher before committing to a listing. Neither ID replaces the old `com.example.baraka30` installation.

```powershell
flutter build apk --flavor qa --release
if ($LASTEXITCODE -ne 0) { throw "QA build failed" }
python tool/check_qa_apk.py "$env:LOCALAPPDATA/Android/Sdk/build-tools/36.1.0"
if ($LASTEXITCODE -ne 0) { throw "APK verification failed" }
adb devices
adb install -r build/app/outputs/flutter-apk/app-qa-release.apk
```

Use Python 3.11+ for the APK verifier. Finish other Flutter commands before building and let Flutter regenerate its release plugin list. A debug registrant can include the dev-only splash generator and cause Java compilation to fail. Install only on an authorized test device. If a different signer already owns the QA package, preserve its data before deciding how to proceed. Keep the existing app installed. Separate packages do not share journals, alarms or preferences.

1. Start offline and choose a city. Read a page for the configured interval, reopen and confirm the credit persisted.
2. Check **More → Privacy and data**, open the license list and return. Create a sample journal entry and try encrypted export and restore on Android 8+.
3. Test one opt-in prayer alert and one Dhikr reminder, then disable them. Avoid enabling duplicate alarms in both installations.
4. Confirm unapproved recitation and study content stays unavailable. Verify the local Quran and Hadith library still open.

### Verified QA update on 16 December 2026

### Mushaf playback in build 1009

Build 1008 exposed an Android crash when a Google Play Services settings check failed while recitation was running. The prayer and Qibla screens now query Android’s location setting directly. Test with location disabled and Play Services unavailable, including after backgrounding and resuming the reader.

1. On a phone with no imported files, hold an ayah, choose a reciter, then hold the ayah and play. Verify that playback starts on the page, that Continue advances to the next ayah and that expanding the mini player opens Listening.
2. Open Downloads and choose a surah. Pause, resume, and confirm offline availability. Check the estimated size before downloading an entire recording.
3. Restart offline and replay the same surah with the same reciter. Check that switching to an uncached reciter shows a connection error in the reader. Only explicit personal recording actions should invoke the Android file picker.
4. Run `flutter test --no-pub tool/verify_recitation.dart` for a live provider check followed by replay with networking blocked.

### Recording recovery in build 1007

On the 2 GB Android emulator, Android reported low-memory terminations during startup and while the system picker was open on build 1006. A subsequent cold launch succeeded. A local recording continued playing when the app was backgrounded and brought back. Build 1007 associates the picker result with its original surah even if Android restarts the activity. The app saves a valid returned file without automatically playing it.

To check recovery on an isolated QA device, open Listening for a known surah. Select the file picker and allow Android to reclaim the background app process before choosing a file. Reopen the same surah and confirm that the copy plays. Verify cancellation leaves a previous copy intact and stopping resets elapsed time. Repeat normal playback on a representative physical device before publication.

### Tafsir and offline storage in build 1006

Open **Offline downloads → Tafsir**. Select Ibn Kathir, Al-Tabari, As-Sa'di, Al-Jalalayn and Al-Qurtubi in turn. Check the edition, language, publisher source, availability and chapter counts separately. A saved chapter can have gaps. In the live Arabic edition of Al-Jalalayn, surah 114 returned five entries and the separate 114:2 request returned 404. Leave missing entries unfilled.

1. In a development build, run `flutter test --no-pub tool/verify_tafsir_switching.dart`. For each Arabic work, the check reads 1:1 and 2:255 and saves surahs 1 and 114. A second repository with networking disabled verifies the stored text. The check deletes the temporary copies. It cannot grant publication rights.
2. Verify **Download**, **Update**, **Remove** and cancellation. A production release must disable a download without the required reviewed hashes. The **Complete edition** action requires coverage for every chapter. Check the five work names and source identifiers with the catalog blocked.
3. Download a provider chapter, switch authors, then reopen the saved chapter offline. Confirm the exact edition and a covered verse are selected. Check that neither screen offers file import or sharing. A legacy import must never appear in the reader or the chapter count. Verify that a changed catalog fails validation.
4. In **Recitation downloads**, choose a local recording for each of two surahs. Verify playback after restart, replacement, cancellation and removal. Listen while navigating away, pause and resume from Android media controls, and disconnect headphones. A file chosen for a surah is a personal recording with no verse synchronization.

### Playback and reminders from build 1005

On the Android 16 x86-64 emulator, updating the 1004 QA installation to universal build 1005 reached the welcome screen, Home and Listening. Android DocumentsUI became unresponsive on the host during file selection. Repeat the picker and playback flow on a physical phone before release.

Build the universal APK. Build 1004 advertised three Android architectures through a plugin but packaged the Flutter engine and compiled app only for ARM64. An x86-64 Android 16 emulator installed it and then failed to load the engine at launch. The verifier now requires both libraries for each architecture.

- Check the Android file picker, cancel, play a local recording, leave the reader, pause from media controls, return, stop and remove the copy. From build 1006, local playback stores one audio-only file per surah up to 32 MiB each in app-private no-backup storage. It does not populate verse history or the verified cache. Remote recordings still require approved digests.
- On first setup, review the preselected prayer, Perpetual Dhikr, spoken Dhikr and daily/weekly reminder switches before saving. Skip or deny notifications to leave alerts unscheduled. Hourly Dhikr runs during the 07:00–22:00 window and respects reader focus and pauses. Android may delay alarms. Check both exact-alarm permission states. Existing installations only gain Dhikr if no prior Dhikr preference exists and prayer alerts and Android notifications are enabled.
- With a prayer location, verify Suhoor reminders 30 minutes before calculated Fajr and Iftar at calculated Maghrib. Change each to a fixed time and disable it. Check that old alarms are removed. Morning and evening Azkar default to 07:00 and 18:00, listening to 19:00, Friday Al-Kahf to 09:00 and Monday and Thursday fasting reminders to 06:00. Check reading and Seerah reminders separately after prayer. Personal schedules still use the user's own times.

### Historical build 1004

Build 1004 is `build/Baraka-Test-1004-arm64.apk` (202,726,393 bytes). SHA-256 is `0765ea42abb3b73932fc6324c0c61aa5419ef68c10b8fe0136891609c054de8a`. The adjacent `.apk.sha256` file covers the same bytes. The package ID and signing certificate match the archived build 1003, and the version code increased. Install over the previous QA version to retain local progress.

The new code requests optional full-screen access for full Azan when selected. Declining it preserves the audio schedule. The compiled APK contains the new permission request and fallback message. All 17 focused tests in `azan_test.dart`, `prayer_ui_test.dart` and `setup_test.dart` passed. Android build-tools 36.1.0 and [the APK verifier](../tool/check_qa_apk.py) confirmed signing, package metadata, ZIP alignment, ARM64 release code and bundled content. ARM64 ELF load segments have at least 16 KiB alignment. No connected device was available for the in-place update or lock-screen delivery test.

Build 1003 remains archived as `build/Baraka-Test-1003-arm64.apk` with SHA-256 `0d1ebb28d3788d5d8043b1c5cbacdbde705dcf4994080f0cb09380d673364d85`.

## Verification record

### Islamic Library and Daily Baraka Streak, 19 December 2026

Uncommitted working tree on `feature/new-features`, Flutter 3.38.6 / Dart 3.10.7, Windows. The library was tested with neutral sample text, because no work is published.

| Check | Observed result |
| --- | --- |
| `flutter test --no-pub` | **503 passed, 2 skipped**. The two skipped tests are the rendering previews, as before this work. |
| `flutter analyze --no-pub lib test tool` | **Passed**. |
| Native JVM checks | **Passed** for `StreakQueue`, `KhatmahQueue` and `DhikrSchedule`. |
| `python tool/test_library.py` | **14 passed**. A sample published with the tool also opened in the app's own parser. |
| `python tool/library.py check` | **Passed** with 15 candidates and 0 published editions. |
| `python tool/test_phase0.py` | **11 passed**. |
| Compact QA packages | arm64-v8a 19,661,412 bytes, armeabi-v7a 19,553,950 and x86_64 19,823,751. `check_compact_apk.py` passed. The x86_64 package has 176,249 bytes left below the limit. |
| Android 16 x86_64 emulator, 3 GB | A refused permission left the reminder off. With the app closed, the morning reminder arrived at 08:00:03 with exact alarms allowed. **Open Adhkar** opened its tab and cleared the notification. Completing Fajr cancelled that evening's reminder. A new time zone rescheduled the next one within 4 to 12 seconds. Once, on a busy emulator, Android held the event for over a minute. The streak survived a restart. English and Amharic screens were viewed. |
| Emulator limits | With 2 GB of memory, Android closed the app for low memory during startup, as with build 1006. After one run the log held two fatal-error lines that were not read before the emulator was closed. A full repeat on the final build had none, and Android's exit history showed no crash. |

Not checked: a physical phone, Android 8, delivery under battery saving, TalkBack by ear, and a downloaded book. No production build was made.

### Working tree, 16 December 2026

Flutter 3.38.6 / Dart 3.10.7, Windows. Re-run against a clean, complete release candidate.

| Check | Observed result |
| --- | --- |
| Prior documentation baseline | **281 passed, 2 skipped** in the original run. Both skipped preview tests then passed in an isolated copy. This predates the QA changes. |
| QA regression tests | **17 passed** in `privacy_screen_test.dart`, `roadmap_test.dart`, `reading_archive_test.dart` and `upgrade_rehearsal_test.dart`. |
| `flutter analyze --no-pub lib test tool` | **Passed**. |
| `flutter analyze --no-pub` | **Passed** after excluding generated build copies from analysis and removing the vendored library naming lint. |
| `python tool/test_phase0.py` | **11 passed**, including a tamper check on the vendored fork. |
| `python tool/phase0.py check` and `python tool/phase0.py release` | **Comparison passed, publication blocked**. The unsigned register covers 986 items and 101 packages. Independent approvals and trusted signatures remain outstanding. |
| Data and audio | 44 Quran files checked for identifier coverage with four known malformed rows. Direct SHA-256 comparison matched 604 scans, 249 Adhkar recordings, four Hadith books and Seerah against project pins. `python tool/check_azan.py` matched five calls and the chime. |
| `VaultTest` on JDK 17 | **Passed** archive round trip, randomization and rejection checks. This does not exercise a document provider or real Keystore. |

No signed release merge, AAB, full device matrix, live recitation or study provider test, pre-launch report or independent scholarly, language or rights approval was verified.

## Reproduction

Use the project root in PowerShell. Install Flutter with matching Dart, JDK 17, Android SDK 36, NDK 27.0.12077973, Python 3 and OpenSSL. Make sure all local source, native components, assets, audit evidence and the Quran fork are included in the candidate checkout. The reviewed tree contains files outside the tracked baseline.

```powershell
flutter --version
flutter doctor -v
java -version
python --version
openssl version
flutter pub get --enforce-lockfile
flutter pub deps --style=compact
flutter analyze --no-pub lib test tool
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
python tool/check_azan.py
python tool/test_phase0.py
python tool/phase0.py check
python tool/test_library.py
python tool/library.py check
```

Record each exit status independently. To reproduce the separate rendering checks on Windows, run these commands in a disposable checkout. The tests write PNG files under `build/`. Review generated images and compare against hardware.

```powershell
$flutterBin = Split-Path (Get-Command flutter.bat).Source
$fonts = Join-Path $flutterBin 'cache/artifacts/material_fonts'
flutter test --no-pub "--dart-define=PREVIEW_FONTS=$fonts" test/companion_preview_test.dart test/qibla_preview_test.dart
```

The following JVM checks need a Kotlin compiler on PATH in addition to JDK 17.

```powershell
$javaSource = 'android/app/src/main/java/com/example/baraka30'
$kotlinSource = 'android/app/src/main/kotlin/com/example/baraka30'
New-Item -ItemType Directory -Force -Path build/release-checks
javac -d build/release-checks "$javaSource/VaultCipher.java" tool/VaultTest.java
java -cp build/release-checks VaultTest
kotlinc "$kotlinSource/KhatmahQueue.kt" tool/KhatmahQueueTest.kt -include-runtime -d build/release-checks/khatmah.jar
java -jar build/release-checks/khatmah.jar
kotlinc "$kotlinSource/DhikrSchedule.kt" tool/DhikrScheduleTest.kt -include-runtime -d build/release-checks/dhikr.jar
java -jar build/release-checks/dhikr.jar
kotlinc "$kotlinSource/StreakQueue.kt" tool/StreakQueueTest.kt -include-runtime -d build/release-checks/streak.jar
java -jar build/release-checks/streak.jar
```

Provider tests are opt-in. With access permitted, run `flutter test --no-pub tool/verify_recitation.dart` and `flutter test --no-pub tool/verify_study_sources.dart` using synthetic requests. Review actual terms, HTTP outcomes, versions and changes before considering new digests. Keep routine CI independent of provider uptime.

## Device and failure matrix

Use disposable synthetic records on API 24/25, 26, 29/30, 31/32, 33, 34, 35 and 36 as relevant. Include a physical compass/camera device, at least one restrictive OEM, small and large screens and a 16 KiB page-size environment. Log candidate digest, model, OS, locale, zone, permission and channel states, expected vs actual result and redacted evidence for each case.

| Check | Exercise | Pass condition |
| --- | --- | --- |
| Cold offline install | Airplane mode before launch. Choose a bundled city, open pages 1 and 604, Arabic, translations, Hadith, Adhkar, Seerah, calendar and planner. | No network required for bundled content. Missing optional panels explain availability. Setup can continue without permissions. |
| Warm offline restart | Save approved fixtures, terminate, reopen offline. Remove a working copy, damage another, then withdraw a fixture digest in a test build. | Originals survive copy loss, approved files replay, withdrawn or corrupt entries never display. No silent edition change. |
| Provider failures | Inject DNS failure, timeout, redirect, 403/404/429/5xx, oversized chunked responses, truncated MP3, swapped language, malformed IDs, missing catalog and valid schema with changed bytes. | Bounded failure preserves the last verified copy. No partial publication, stale success indicator or incorrect passage. Test release policy separately from debug previews. |
| Page settlement | Swipe rapidly, interrupt at 29 seconds, cover the view, switch tab, lock, rotate, play audio and return. Repeat with confirmation, adaptive timing, two-page spread and partial 610-page overlaps. | No credit during motion or after interruption. One credit per eligible ID. No stale credit after plan restart. Check `reading_pace_test.dart` and `reading_continuity_test.dart`. |
| Multiple rounds | Start two rounds at 603. Mark 603, 604 then 605. Undo 604 and reopen. Repeat with 30 rounds and 18,120 as the upper ID. | Page 1 of round two has ID 605. The earliest gap becomes next. Revisits do not inflate counts. Corrections restore quota and preserve unrelated notes. |
| Quotas and missed days | Try 604/30, zero prayer weights on selected slots, heavy free days, a rest day, three misses, pause/resume, overdue plan, exact completion and restart. | Day one target 21 for equal default pacing. Five integer shares sum to target. Rest and pause suppress alerts, pause moves deadline on resume, history remains intact. |
| Midnight and calendars | Cross midnight foreground and suspended, month and year end, leap day, DST gap and overlap, and ±2 Hijri shift. Change the clock both ways. | Dated credits remain on their original dates. Day and month compatibility lists reset only at their boundaries. Streak allows yesterday. Hijri changes leave ledger dates intact. |
| City, GPS and Qibla | Compare city zone to phone zone, approximate vs precise fix, stale fix after travel, manual override, disabled GPS, missing sensors, camera denial, high latitude and Asr preferences. | Validate against [comparison evidence](../audit/PRAYER_COMPARISON.md) and local reference. No invented time when calculation fails. Compass-only changes leave prayer plans alone. Refresh saved GPS after travel. |
| Salah and Azan | Deny notifications and exact access, disable channel, block popup, test early notification, Fajr selection, DND, silent mode, removed custom URI and Bluetooth. Reboot, update package and change zone. | Full-call opt-in handles denial. Check inexact notification fallback, absence of duplicate playback and accessible dismissal. Native exact delivery needs lateness under 90 seconds for playback. Events over ten minutes late are skipped. |
| Idle and renewal | Compare foreground, locked, process death, Doze, battery saver and force-stop. Exercise weekly and 30-day horizons. | Record delay separately from loss. Refresh standard prayer events within seven days and full calls within 30. Do not promise delivery after force-stop. Relaunch and verify a fresh schedule. |
| Khatmah notifications | Complete a block before its alarm, snooze, enter quiet hours, change delays, test a late slot and tap after cold start. | No duplicate completed block. Check 20-minute spacing and 90-minute grace. Tap resolves current unread ID. Evening follow-up stays on its date. |
| Streak reminders | Complete an activity before a reminder, then after it is shown. Change the time, zone and city, restart, update the app, block its notification channel and tap a reminder and each button after a cold start. | Nothing arrives for a completed day. A shown reminder disappears on completion and at midnight. None arrives over 90 minutes late or on the next date. Each tap opens one screen once. |
| Library downloads | With synthetic approved fixtures, pause and resume on a lost connection, fill storage, damage a saved file, publish a corrected chapter and withdraw an edition. | Earlier text stays readable until the new copy is verified. Damaged or withdrawn files never open. Places, notes and highlights stay. |
| Perpetual Dhikr | Test 15/1,440-minute endpoints, overnight window, Friday Maghrib boundary, prayer silence (−5/+15 minutes), reader focus, snooze, pause, widget and duplicate action token. | One eligible rotating alarm. One count per valid action. Hidden personal text remains private by default. No phantom guided counts. Test notification is independent. |
| Listening | Cancel and resume mid-Juz, switch Wi-Fi to mobile, exhaust space, simulate service timeout, route changes and audio focus loss. | Verified verses persist, required saves report failure, service and wake lock end, and no reading credit comes from listening. |
| Backup and upgrade | Seed v1, v2, prior app and undated records. Test merge vs replacement, wrong passphrase, tamper, >8 MiB, bad refs, malformed dates, interrupted writes, low disk and unavailable Keystore. | [Archive contract](DATA_MODELS_AND_STORAGE.md#backup-and-restore-contract) holds. Original records or committed result reopen consistently. No imported alarm permissions, event payloads or location. Verify three-snapshot retention and deletion. |
| Privacy and accessibility | Check six languages, RTL/LTR, large text, TalkBack, glyphs and four withheld translations. Inspect share sheets, clipboard, recents, lock screen and logs with synthetic markers. | No sensitive output beyond the user's explicit action. No clipped controls or invented replacement text. Correct citations and notices remain reachable offline. |

On a dedicated Android test device, capture pending alarms before and after idle. Set reminders in the UI first. Use a test device with no real user data because system diagnostics can contain details from other apps.

```powershell
adb shell dumpsys alarm | Select-String 'app.baraka30.worship.qa'
adb shell dumpsys battery unplug
try {
    adb shell dumpsys deviceidle force-idle
    adb shell dumpsys deviceidle get deep
    # Let a scheduled test event become due and record actual behavior.
    Read-Host 'Press Enter after observing the scheduled event'
} finally {
    adb shell dumpsys deviceidle unforce
    adb shell dumpsys battery reset
}
```

Use the production package filter only when testing the signed production variant. Repeat without forced idle for a control. An emulator cannot certify OEM battery behavior, physical sensor calibration or audible delivery.

## Release gates

1. **Freeze the candidate.** Review the diff and untracked files. Confirm the final application ID with the publisher. Establish the upload key and configuration described below. Update `version: name+code` in [pubspec.yaml](../pubspec.yaml) with a unique code greater than every prior Play upload. Avoid unrecorded CLI overrides. Rebuild generated icons, locales or datasets only when inputs changed. Complete these changes before signing the review register.
2. **Reconcile dependencies.** [check_origins.py](../tool/check_origins.py) fingerprints the vendored Quran fork, and [phase0.py](../tool/phase0.py) checks the exact allowed path, version and tree digest against the registered files. Review the adaptation and its content licenses independently. Other local package paths remain blocked.
3. **Refresh evidence in an isolated review checkout.** With network access authorized, `python tool/check_origins.py` and `python tool/check_datasets.py` rewrite evidence files. Preserve signed baselines. Review all differences, including malformed rows and upstream version changes. Run the native dependency comparison below with the Gradle wrapper. It writes `build/android-runtime.json` and fails on disagreement with [the baseline](../audit/android-runtime.json). Inspect artifacts, hashes, exclusions and advisories before accepting any changes.
4. **Qualify content.** Resolve the [source and rights gaps](EXTERNAL_SOURCES_AND_RESILIENCE.md). Record item entries in [reviews.json](../audit/reviews.json) with matching `sha256`, `state` approved, reference, edition, rights, reviewer, secondReviewer, languageReviewer, ISO date and evidence. The three reviewers must be distinct. Complete [service](../audit/services.json) and [dataset](../audit/datasets.json) attestations. Expand service coverage for every current origin and edition. Include only independently approved digest IDs in [resource_manifest.dart](../lib/services/resource_manifest.dart). Exclude or clearly disable unavailable features.
5. **Review and sign.** When inputs are ready, `python tool/phase0.py snapshot` creates an unsigned candidate. Inspect the register diff. Run `python tool/test_phase0.py` and `python tool/phase0.py check`. Independently verify identities and provision public PEM SHA-256 fingerprints in [trusted.json](../audit/trusted.json). Required roles are `scholar`, `second_review`, `language`, `rights`, `engineering` and `publisher`. Each signs the exact bytes of [register.json](../audit/register.json) using SHA-256 and a separate private key. Store only `audit/signatures/{role}.pem` and `{role}.sig` in the signatures directory. Protect CI, trust roots and release branch separately. Re-review changes to signed inputs.
6. **Enforce.** Run `python tool/phase0.py release`. Gradle attaches this command to pre-release, package, bundle and assemble tasks. [CI](../.github/workflows/phase0.yml) runs audit tests and comparison on push, pull request and manual dispatch, with the release check on tags or manual dispatch. It does not run the Flutter suite or publish. Require the full checks for promotion. Stop on any failure.

```powershell
Push-Location android
try {
    .\gradlew.bat -I ../tool/android_inventory.gradle :app:inventoryRuntime
    if ($LASTEXITCODE -ne 0) { throw "Review native inventory" }
} finally {
    Pop-Location
}
```

### Configure signing before the candidate freeze

- For an existing app, confirm the registered identity, upload certificate and Play app signing certificate first. An application ID change creates a separate install and cannot update the old local store.
- For a new app choose [Play App Signing](https://developer.android.com/studio/publish/app-signing). Generate the upload key in the publisher's controlled environment if one does not exist. For example, the following prompts for credentials. Store the keystore outside the checkout with secure recovery copies. Keep release credentials separate from all six content-review keys.

```powershell
keytool -genkeypair -v -keystore "$HOME/baraka-upload.p12" -storetype PKCS12 -alias upload -keyalg RSA -keysize 2048 -validity 10000
keytool -list -v -keystore "$HOME/baraka-upload.p12" -alias upload
```

- Follow [Flutter's Kotlin DSL signing steps](https://docs.flutter.dev/deployment/android). Provision `storeFile`, `storePassword`, `keyAlias` and `keyPassword` through CI secrets or an ignored `android/key.properties`. The [app Gradle](../android/app/build.gradle.kts) binds these to the production flavor and fails the publication task when missing. Use a keystore path outside the project with forward slashes on Windows. Do not fall back to debug signing. Check the signer SHA-256 against the expected **upload** certificate. Installed Play builds use the **app signing** certificate.
- Confirm the merged release permissions, [foreground service declarations and privacy decisions](SECURITY_AND_PLAY_STORE_COMPLIANCE.md) before completing the freeze. Remove unsupported claims from the listing.

## Build and verify the bundle

After the reviewed inputs, gates and signing configuration are in place, build from the approved checkout. Preserve the same lockfile. This example uses optional Dart obfuscation. Use a protected symbols directory unique to this version.

```powershell
python tool/phase0.py release
if ($LASTEXITCODE -ne 0) { throw "Publication review failed" }
$symbols = Join-Path $HOME ("baraka-symbols/" + (Get-Date -Format 'yyyyMMdd-HHmmss'))
flutter build appbundle --flavor production --release --obfuscate --split-debug-info="$symbols"
if ($LASTEXITCODE -ne 0) { throw "Bundle build failed" }
$bundle = 'build/app/outputs/bundle/productionRelease/app-production-release.aab'
Get-FileHash -Algorithm SHA256 -LiteralPath $bundle
jarsigner -verify -verbose -certs $bundle
keytool -printcert -jarfile $bundle
java -jar $env:BUNDLETOOL_JAR validate --bundle=$bundle
java -jar $env:BUNDLETOOL_JAR dump manifest --bundle=$bundle --module=base
```

Set `BUNDLETOOL_JAR` to a verified local bundletool JAR. Inspect all outputs, including signer details and warnings. Confirm the emitted path from Flutter and verify that `jarsigner` reports a verified signed archive. Reject unsigned, unexpected or debug certificates.

- [ ] Record application ID, version name and code, min and target SDK, exported components, queries, backup rules, permissions, exact-alarm/full-screen behavior and service types from the final manifest.
- [ ] Confirm R8 and resource shrink tasks executed for the release variant. Preserve `build/app/outputs/mapping/productionRelease/mapping.txt`, Dart symbols, available native symbols, bundle hash, dependency report and review evidence under the same build ID. Test deobfuscation with a synthetic trace.
- [ ] Verify packaged content and licenses after shrinking. Play every local Azan and chime, render widgets, load Arabic fonts, backgrounds and notifications. Confirm 604 pages and required data in delivered splits. Check [compressed size limits](https://support.google.com/googleplay/android-developer/answer/9859372?hl=en) using actual device delivery sizes. Source asset bytes alone do not predict Play size.
- [ ] Verify [16 KiB page-size compatibility](https://developer.android.com/guide/practices/page-sizes) for all delivered native libraries and test on a matching system. Check both cold installs and same-signer upgrades through Play testing. An upload-key-signed local APK may not update a Play-signed install.

## Play promotion and recovery

1. Upload the verified AAB to internal testing only after project authorization and release checks. Use Play-generated splits for fresh install, prior-version upgrade and interrupted restore tests. Review pre-launch crashes, ANRs, accessibility, screenshots, background limits, size and SDK warnings. Resolve blockers and repeat on the exact candidate.
2. Complete store listing, localized screenshots, supported countries, contact, content rating, target audience, ads, app access, Data safety, privacy policy, permissions, services and applicable declarations. Use [the worksheet](SECURITY_AND_PLAY_STORE_COMPLIANCE.md#data-safety-worksheet). Verify all promotional features are available in the distributed build.
3. Conduct closed testing. For [personal accounts created after 13 November 2023](https://support.google.com/googleplay/android-developer/answer/14151465?hl=en), meet Play's current minimum of 12 continuously opted-in testers for 14 days before applying for production access. Record findings and fixes. Confirm actual Console eligibility.
4. Obtain release-owner approval. For first publication, finish testing before production availability. For eligible updates choose a small staged cohort, review Android vitals and support reports on progress loss, timing, permissions and content, then expand deliberately. Follow [Play release controls](https://support.google.com/googleplay/android-developer/answer/9859348?hl=en).
5. Halt an update rollout on data loss, wrong religious content, privacy exposure, repeated alarms or serious stability regression. Preserve evidence without user records. Withdraw affected resource digests. Build a corrected **higher version code** with compatible storage, re-run gates and repeat internal qualification. A halt cannot remove already installed builds. Avoid uninstall instructions that would erase local progress.
