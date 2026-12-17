# Baraka

Baraka is a Flutter app for daily Quran reading, prayer, Adhkar and Islamic study, with planning tools for Ramadan and year-round use.

**Android release status · Blocked pending review and signing.** The feature guide below describes development capabilities. Network editions are subject to separate approval.

## Quran study and offline listening

Long-press an ayah and select **Deep Tafsir**. Tap the numbered heading to open meaning, revelation context, primary Tafsir, scholarly commentary, Hadith, related verses or practical lessons. Bookmarked and highlighted sections reopen from **Saved & notes**. The pinned work selector keeps the same ayah when switching between Ibn Kathir, Al-Tabari, As-Sa'di, Al-Jalalayn and Al-Qurtubi. **Offline downloads → Tafsir** shows edition sources, available languages, and saved chapter coverage. Download, update or remove provider chapters there. [Study sources](lib/tafsir/README.md) explain edition provenance and review status. Unreviewed remote editions remain unavailable in production.

In **Baraka Test** on Android, long-press an ayah and choose **Play Audio** or **Continue audio from here** to listen in the Mushaf. Use **Reciter** to change the voice. **Player** or the mini player’s title opens the full Listening screen.

**Downloads** on the ayah menu and **Offline downloads → Recitation downloads** open the same library. Choose a recording and download a page, surah, juz or the entire Quran. EveryAyah receives the requested verse paths. The app verifies and saves each ayah in private storage for offline replay. **My recordings** is a separate option for personal surah files. Production recordings still require review.

## Test Baraka on Android

The **Baraka Test** build uses release-mode Flutter code, a local test signature and the separate package `app.baraka30.worship.qa`. It installs alongside earlier Baraka packages. Use sample data and keep your existing installation. This build supports Android 7.0 or later on ARM64, 32-bit ARM and x86-64.

```powershell
flutter pub get --enforce-lockfile
flutter build apk --flavor qa --release
```

Open `build/app/outputs/flutter-apk/app-qa-release.apk` on the test device. See [artifact checks and first-run tests](docs/TESTING_AND_RELEASE_RUNBOOK.md#local-qa-build). Production uses a separate package, key and publication checks.

## Engineering and release documentation

Start with the [documentation hub and system diagram](docs/README.md).

| Guide | Use it to |
| --- | --- |
| [Architecture](docs/ARCHITECTURE.md) | Trace page credit, reminders, routing and dependencies |
| [External sources and resilience](docs/EXTERNAL_SOURCES_AND_RESILIENCE.md) | Check editions, rights, endpoints and outage behavior |
| [Security and Google Play](docs/SECURITY_AND_PLAY_STORE_COMPLIANCE.md) | Review permissions, privacy and Data safety answers |
| [Data models and storage](docs/DATA_MODELS_AND_STORAGE.md) | Maintain records, backups and migrations |
| [Testing and release](docs/TESTING_AND_RELEASE_RUNBOOK.md) | Reproduce checks and prepare a signed Android bundle |

## Reading goals

It is designed for two groups:

1. People who are struggling to read Quran consistently and need structure.
2. People who can read well but do not have a clear daily plan.

The app helps both groups build a simple, repeatable routine with progress tracking, prayer-time awareness, dhikr support, and guided Quran reading.

---

## Who this app is for

### 1) Beginner or inconsistent reader

Use Baraka if you are asking:

- “Where do I start?”
- “How much should I read today?”
- “How do I keep going every day?”

Baraka gives you:

- a daily target,
- a monthly target,
- a checklist you can mark manually,
- and a safe “Go to Reading” return button if you accidentally move away from your reading page.

### 2) Good reader but no plan

Use Baraka if you can read Quran well but want:

- clear Ramadan completion goals,
- page-based tracking,
- and accountability without over-complication.

---

## Main functionality

## Azan and prayer reminders

Prayer times default to **Current location**. With permission, Baraka checks your location on open and resume, then updates prayer times and reminders as you move about 1 km. It saves the last fix on your device. Select a city on Home or Prayer to stop automatic updates. Choose **Use my location** to switch back after a fresh fix.

On Android, **Prayer → Daily routines → Travel → Update prayer times while locked** keeps location updates running with an ongoing notification while the screen is off. This is optional. If Android stops Baraka, reopen it to resume updates. Selecting a city turns off this option.

For spoken reminders, open **Daily reminders → Perpetual Dhikr → Phrases, timing & delivery**. Enable **Send reminders** and **Recite each Dhikr**. Pick one or more built-in phrases, then try **Test notification**. Android controls banners, lock-screen visibility and notification volume.

During first setup, review **Azan alerts**. Android starts with full Azan selected for the five daily prayers and **Full screen when locked** switched on. Tap **Allow and save** to review notification, alarm and full-screen permissions, or **Skip** to continue without alerts. If you decline full-screen access, the Azan can still play with a notification. iOS offers prayer notifications.

Open **Home → Azan alerts** to change all prayers together or choose a mode for each prayer. On Android, tap a recording to preview and select a voice. Fajr has its own recordings. For notification-only prayers or early reminders, choose the device sound, soft chime, vibration or silent mode. Full Azan still plays at prayer time when you add an early reminder.

Reopen Baraka weekly for standard reminders and within 30 days for full calls. Android silent mode and Do Not Disturb can mute playback.

## Home page

- Prayer timing section (12-hour format with AM/PM).
- Daily inspiration cards:
  - Ayah of the Day,
  - Dua of the Day,
  - Hadith of the Day.
- Daily checklist (manual checkboxes, not auto-checked by page reading).
- Language-aware content for supported app languages.

## Quran page

- Mushaf-style page reading (604 pages).
- Default first-time open in Reading Mode (translation hidden by default).
- Optional translation mode and translation language picker.
- Verse interactions:
  - play verse audio,
  - highlight/unhighlight,
  - show translation,
  - continuous playback.
- Continuous playback can auto-move to the page of the currently playing verse.
- Bookmark support:
  - save/remove bookmark,
  - jump to bookmark.
- Navigation tools:
  - go to page,
  - Surah index drawer.
- Progress bars:
  - Daily,
  - Ramadan (monthly),
  - Mushaf position.
- Safety return flow:
  - If user jumps/swipes away from reading page accidentally,
  - “Go to Reading” action appears in the Daily progress row,
  - user can return in one tap.

## Planner page

- Set Quran completion goal (number of rounds in Ramadan).
- Automatically calculates:
  - daily pages target,
  - monthly target,
  - per-prayer reading split.
- Shows daily and monthly progress against your selected goal.

## Dhikr page

- Tap-based tasbih counter.
- Supports multiple dhikr options.
- Optional vibration feedback.
- Quick reset flow.

## Hadith study

The Hadith library is available offline in **More → Hadith**. Search across all four collections, or select a collection and use **All chapters** to browse by title or number. The same search field works inside bookmarks. **Reset** returns to the four books.

| Collection | Reports in the bundled edition |
| --- | ---: |
| Sahih al-Bukhari | 7,277 |
| Sahih Muslim | 7,459 |
| Riyad as-Salihin | 1,896 |
| 40 Hadith Nawawi | 42 |

These are 16,674 records, including material such as the introduction to Sahih Muslim. They can include multiple narrations of the same report. Numbers are local to the bundled AhmedBaset / hadith-json edition. A number in a printed book or on Sunnah.com can refer to a different report.

| To find | Enter or select |
| --- | --- |
| Words in any order | `deeds intentions` or `إنما الأعمال` |
| A phrase in order | `"by motives"` or enable **Exact phrase** |
| A local report | `#42`, `Muslim 42` or `البخاري ١` |
| A hadith chapter | `chapter 3` or `chapter knowledge` |
| Reports citing a Quran verse | `2:255` or `٢:٢٥٥` |
| A topic or narrator | Open **Search filters**. Topics use keywords and narrator names are extracted from English introductions. |

Verse search looks for explicit references printed in the text, including recognized ranges. It cannot identify every quotation or commentary. Select a verse reference below a report to open Quran study at the first verse of that citation.

**Reading settings** remembers Arabic, English or both and text size on the device. Focus mode hides the tools. Previous and next follow the collection order. Bookmarks and the last report work with the existing Home and reflection features.

### Sources and review priorities

**Sahih collections** limits results to the main texts of Bukhari and Muslim, excluding Muslim’s introduction. The filter uses the collection label. **Source & grading** distinguishes that label from a citation, grading language found in a report, or an absent grade. No independent assessment of authenticity has been performed. The English text of Muslim #6292 includes a marked editorial translation pending review.

Before adding an individual authenticity filter, have qualified reviewers verify the report, named grading authority, exact source and any differing assessments. Preserve edition-specific IDs when adding a verified mapping to other numbering systems. Review distribution permissions and every new translation, starting with the most requested language. Keep missing translations identifiable and retain the original Arabic.

## Offline downloads page

The current approval manifest is empty. Chapter translation downloads require approval even in debug. Internal debug builds can preview pinned recitations and study editions. The bundled reader remains available offline.

- Download translation files by Surah, Juz, or all Surahs.
- Download recitation audio.
- Set preferred offline translation/reciter.
- Toggle using downloaded translation/audio when available.

---

## Progress behavior (important)

- Daily and monthly counters roll over with the local calendar. The Khatmah ledger keeps credited pages across those boundaries.
- Checklist items are manual so prayer tracking stays honest.
- The reader credits each page once per round after a settled reading interval, 30 seconds by default. Audio following and fast swipes do not earn credit.

---

## Language and translation support

The app has in-app language support and localized UI text.

For maintainers/translators, Baraka includes a hybrid translation workflow:

- machine translation draft + manual review.

Files:

- `assets/i18n/translation_workbench.csv`
- `assets/i18n/translation_workbench.json`
- `assets/i18n/README.md`
- `tool/export_i18n_workbench.dart`

Regenerate translation workbench:

`dart run tool/export_i18n_workbench.dart`

---

## Recommended usage path

### If you are a beginner

1. Open Planner page and choose 1 round (or your comfortable goal).
2. Open Quran page and read from Reading Mode.
3. Watch Daily progress bar and complete your target pages.
4. Use Home checklist to manually confirm prayer + worship routine.

### If you are already fluent

1. Set a higher rounds goal in Planner.
2. Use Quran page bookmark and page search for efficient flow.
3. Use continuous playback for revision/listening sessions.
4. Use “Go to Reading” if navigation is interrupted.

---

## Why Baraka helps

- It removes the “Where do I start?” problem.
- It separates planning from execution.
- It supports consistency more than intensity.
- It is useful for both weak-routine and strong-reading users.

---

## Development

### Run

1. Install Flutter SDK.
2. From project root:

`flutter pub get`

`flutter run`

### Test

`flutter test`

---

May Allah place barakah in your reading, understanding, and consistency.
