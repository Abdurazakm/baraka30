# Baraka30 learning edition

This development edition keeps the existing 36 chapter IDs and three story anchors per chapter. Each chapter has a short reading, a story, two companion studies, a question and a reflection prompt. The Arabic and Amharic stories are condensed draft retellings. The companion studies contain editorial commentary. Independent scholarly and language review are pending.

## Reviewing the edition offline

Open [Seerah review](SEERAH_REVIEW.html) in a browser. It contains the 36 chapters, their citations, study prompts, summaries and quizzes. Export your review notes to keep a copy, then import that file to resume. The review page checks the edition before accepting an import. It does not send notes or change the app. Run `python tool/study_review.py` after changing the reading material to regenerate the page.

## Finding the tools

- In More, use the star beside any tool to pin it. The top card resumes a chapter. Seerah opens Today. Journey lists chapters by era. Explore indexes companions, qualities and places. Library opens highlights and the notebook. Progress sets a rolling seven-day goal. Completing a reading, studying a source, exploring a profile or place, saving a reflection or answering a review counts once per day. Previous chapter-open dates remain in the archive.
- The timeline filters periods. The map is a schematic for exploration, with a short place description and a chapter link. Its curves are illustrative. Use a separate mapping app for travel.
- Use Reading settings for language, text size and depth. Tap a paragraph to highlight it. Long press or select Related evidence for relevant references. A reference may support only part of a paragraph. Story, Sources and Review are independently accessible.
- Finishing a chapter starts a review the following day. Correct answers on due dates extend the next interval to 3, 7, 14 and then 30 days. Early practice leaves the due date in place. Misses reset the interval to one day. Self-assessment and correct multiple-choice responses share this schedule. The recorded count reflects prior correct answers.
- Prayer-linked Seerah reminders are opt-in. The app uses the selected prayer city and schedules a rolling week of inexact local reminders. Refresh by opening the app regularly. Each study activity is also available without alerts or location.
- The notebook and shared-device study plan use the journal lock when enabled and the private preference store on Android. The chapter list share action omits notes, nicknames and marks. Reading backups include notes, group plans and recall dates. Only export a plain backup if disclosure of this information is intended.
- Listen offline checks for an authorized bundled recording in Detailed mode. See assets/audio/seerah/README.txt. This build contains no recorded Seerah narration. Android speech synthesis uses a locally installed voice. The voice installer may need internet access. Availability and pronunciation vary by device.
- Appearance controls the reading paper tint and spacing of the Seerah and Hadith readers. The global theme, Arabic script, text size and easy reading settings are available there too.
- In Hadith, use Topics & search options for keyword groups, a phrase or English narrator attribution. Search ignores Arabic vowel marks, folds common letter forms and accepts Arabic and Persian digits. Narrator labels are extracted from English introductions. A label can be incomplete or ambiguous. This is not a chain analysis.
- Flag a reading or narration to save a local correction. Go to Sources and review to mark it reviewed locally or share it with a chosen recipient. There is no automatic submission or external reviewer connection.
- Calendar has an upcoming dates button with estimated countdowns that use the selected offset. In reminders, Earlier today lists elapsed scheduled times. Dismissal applies to that day only. The screen cannot tell whether Android delivered an alert. Refresh schedules reapplies saved settings.
- The planner uses existing outstanding-page quotas and adds 14 daily bars. Charity Journal has a yearly chart button. Monetary totals remain separate by currency. Service is counted by entry.
- In Family reading, create a goal, choose Share encrypted progress and exchange the passphrase through a separate trusted channel. On the second phone choose Receive progress and paste the code into an empty or identical circle. Preview the aliases and count before merging. Send a fresh code back to update the first device. Repeated imports combine completed portions by set union. Clearing a check locally does not revoke a mark on another phone. Use a new circle or distinct aliases for another cycle. The ordinary Share progress action sends readable text.
- Pilgrimage counters have an input lock and a separate keep-awake toggle. The lock prevents accidental changes to both counts. It does not disable Android device security.
- Existing recitation downloads save verified verses individually for resumption. Core reading files remain bundled with the app. Optional working copies use local integrity checks.

## Data handling

The Android preferences adapter encrypts values for journal days, reflections, notes, giving and circle records, local corrections, staged recovery records and snapshots. It uses authenticated encryption with a key held in Android Keystore. Existing values migrate on opening the app. The adapter preserves the existing SharedPreferences interface. The running app holds decrypted values in memory. Key names and dates in keys remain visible. Use the journal lock to guard access in the app.

Daily backups are opt-in. They run on startup or app lifecycle transitions when at least 24 hours have elapsed. Up to three current local snapshots are retained. Removing the app or losing the device key can make them inaccessible. Use passphrase-protected file export for a portable backup. A plain export contains private data. Restoring a current backup replaces matching entries and active plan data. Other entries are kept. Restore history keeps the most recent ten successful operations. The options for a manual backup and circle transfer use the existing Android 8+ passphrase cipher.

## Source traceability

The [source audit](MORE_AND_SEERAH.md) explains the editions and review limits. The reader uses the [Hadith JSON transcription](https://github.com/AhmedBaset/hadith-json) and an offline cross-reference table generated with [Hadith API](https://github.com/fawazahmed0/hadith-api) Arabic data. The two comparison files are pinned by SHA-256. The comparison edition supplies no individual grades for these Bukhari or Muslim records. Collection provenance and labels found in a text cannot substitute for individual authentication.

Run `python tool/link_reports.py` to reproduce reference links. It normalizes full Arabic text and accepts unique destinations. The script accounts explicitly for combined reports, including Muslim 2502–2503 and 2769a, and one extra alif in the local transcription of Muslim 160a. The match is a cross-reference check. Verify every narration in its full context before publication. In particular review the [first revelation](https://sunnah.com/muslim:160a), [boycott](https://sunnah.com/bukhari:3882), [early teachers](https://sunnah.com/bukhari:3925), [pilgrimage](https://sunnah.com/muslim:1218a), and [Tabuk](https://sunnah.com/muslim/50/62).

Run `python tool/check_learning.py` with an optional debug APK path. The APK check compares the books and 604 page hashes, checks the ZIP and looks for learning code and Android channel names. Run Android SDK apksigner separately. The new automated tests are in [roadmap_test.dart](../test/roadmap_test.dart).

## Android build 1023

The two debug APKs were packaged from a snapshot under `build/road`. Later changes to the working tree require a new build. Choose the arm64-v8a APK for compatible phones and the x86_64 APK for a matching emulator. Each file has a corresponding SHA-256 checksum. The snapshot passed 38 feature and storage tests plus 8 reader and smoke tests. Package checks included signatures, bundled reading data, 604 page hashes and all 43 translation assets.

In the Android emulator the 2 GB configuration reached setup but Android terminated the app under memory pressure. The 4 GB configuration reached setup and the home navigation in airplane mode. Both Baraka30 and Android System UI showed response warnings during startup. This run did not verify the full reading flow on Android. Repeat offline startup and reader navigation on a physical phone before distribution, including a low-memory device.

## Before public distribution

Obtain human review of the Seerah chronology and its attributions, narrator labels, grades, translation quality and rights for every edition. Full multilingual narrative translations, recorded narration, geographically surveyed historical maps and continuous server synchronization are outside this build. Check physical devices for battery restrictions, offline voice installation, accessibility, vibration, encrypted migration, document picker cancellation and loss of connectivity mid-download. Keep the release approval checks enabled.
