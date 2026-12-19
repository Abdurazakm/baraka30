# Data models, storage and migrations

[Handbook](README.md) · [Reading flow](ARCHITECTURE.md#from-page-movement-to-a-salah-reminder) · [Privacy review](SECURITY_AND_PLAY_STORE_COMPLIANCE.md) · [Restore tests](TESTING_AND_RELEASE_RUNBOOK.md)

## Storage boundaries

The app uses legacy SharedPreferences, JSON strings and lists, application-private files, bundled assets, Android Keystore and user-selected document providers. No Hive boxes, runtime SQLite database, ORM or server-side profile were found. The [word-study importer](../tool/import_word_study.py) reads SQLite during preparation. Plugin-owned stores such as scheduled notifications have their own lifecycles.

| Location | Contents and retention |
| --- | --- |
| Android `FlutterSharedPreferences` | Logical keys below have physical prefix `flutter.`. The Flutter singleton caches decoded values. Native receivers and widgets read specific strings directly. Never change prefix or backend without migrating those consumers. |
| Native private preferences | `azan_queue` stores `plan` and alarm health, `prayer_widget` stores JSON `labels` and `plan`, `khatmah_goals` stores armed, last, posted and snooze state, `dhikr_delivery` stores rotation, counts and action tokens. Separate from exported records. |
| Application support | `offline-books/{basename}`, `study/{sha256(UTF8(resourceID))}.json` (includes plain morphology bytes), `recitations/v1/{key}/{chapter}/{ayah}-{digest}.mp3`. Hash names and integrity checks provide no confidentiality. |
| Application documents | `offline_quran/translations/{key}/surah_{S}.json`, `offline_quran/audio/{key}/surah_{S}/`. [AudioChapter](../lib/services/audio_chapter.dart) publishes a complete pack through the `active` pointer to a generation containing `ayah_{A}.mp3`. |
| Other Android files | `noBackupFilesDir/seerah-recordings/{lang}-{1..108}.audio` for imported en/ar/am audio. [SeerahRecordings](../android/app/src/main/kotlin/com/example/baraka30/SeerahRecordings.kt) validates content URI, 32 MiB limit, audio, absence of video and duration before rename. Custom Azan uses a persisted URI grant. `cacheDir/adhkar_cards/` holds share images. |
| Immutable content | [Inventory](EXTERNAL_SOURCES_AND_RESILIENCE.md#packaged-originals-and-import-provenance). The app can remove working copies independently. Removing app data also removes progress and internal snapshots. External documents remain under the selected provider's control. |

[PrivateStore](../lib/services/reading_privacy.dart) wraps the platform interface before preferences load. On Android the exact logical prefix list is `user_lat`, `user_lng`, `prayer.city`, `qibla.rooms.`, `personal.azkar.`, `journal.`, `reflection.`, `local.v1.`, `circle.`, `note.`, `seerah.note.`, `seerah.group`, `reading.restore.`, `snapshot.`, `correction.`, `streak.` and `shelf.`. Matching **values** are JSON-encoded and stored as `b30.secure.v1:` plus Base64 of a 12-byte IV and AES-256-GCM ciphertext with 128-bit tag. [ReadingTools](../android/app/src/main/kotlin/com/example/baraka30/ReadingTools.kt) binds the physical name as authenticated data. A legacy clear value is sealed on load. Names, dates in keys, cached values and remaining fields stay outside this encryption. Other platforms use the underlying store without this Android protection.

Local encryption uses Keystore alias `baraka30.local.v1`. Keep its lifecycle independent of the reading-plan version. Changing or losing that key makes the protected data unreadable.

## Khatmah ledger

[Plan](../lib/features/khatmah/plan.dart) and [store](../lib/features/khatmah/store.dart) own the schema. Dates below are device civil `YYYY-MM-DD`. Plan arithmetic represents the same year, month and day at UTC midnight to count days across timezone changes. Alarm instants are epoch milliseconds. `minute` means a local integer in 0–1439.

`khatmah.v1` is one JSON **string**. This minimal example is in the form accepted by the archive reader after native events are stripped.

```json
{
  "plan": {
    "start": "2026-12-16",
    "rounds": 2,
    "days": 30,
    "first": 603,
    "weights": [1, 1, 1, 1, 1],
    "pages": {"603": "", "604": "2026-12-16"},
    "afterPrayer": false,
    "evening": null
  },
  "events": {}
}
```

| Field inside `plan` | Type, meaning and constraints |
| --- | --- |
| `start`, `opened` | Required parseable start date and optional original opening date. Archive limits the start year to 1900–2200. |
| `rounds`, `days`, `first` | Integers 1–30, 1–604 and 1–604. Defaults for new plans are 1, 30, 1 before applying saved settings. |
| `weights` | Five integers 0–99 in Fajr, Dhuhr, Asr, Maghrib, Isha order. At least one positive. |
| `pages` | Object from decimal absolute ID in `first..604×rounds` to date. Empty string means a legacy credit with unknown date. An ID occurs once. Display page is `(id − 1) % 604 + 1`. |
| `afterPrayer`, `evening` | Boolean and nullable minute. The archive sanitizes both. |
| `partial`, `folios` | Optional object of ID 1–18,120 to `surah:ayah` string and list decoded as a set of 1–18,300 folio IDs. Partial references have a syntax check. Verify actual verse membership separately. |
| `targets` | Date to historical target integer. `_commit` records targets for dated reading. The importer accepts 0–86,400 through a shared counter validator. |
| `activity` | `date/{read,revision,paper}/{0..5}` to integer seconds 0–86,400. Six four-hour buckets per civil day. |
| `times` | Decimal ID 1–18,120 to visit seconds 1–600. Used for pace. `partial`, `folios`, `targets`, `activity` and `times` default empty. |
| `rhythm` | Optional [Rhythm](../lib/features/khatmah/rhythm.dart) object, defaults below. |

`rhythm.profile` is beginner, regular (default), advanced, tajweed, memory, busy or printed. `free` is a Monday-first weekday mask 0–127 (96), `factor` 1–4 (1), `baseline` 0–18,120 (0), `mode` Everyday (default), Ramadan, Travel, Study or Custom. `limits` and `windows` map up to 5,000 dates each to integers 0–18,120. `styles` maps dates to five weights, each 0–18,120, at least one positive. `freeWeights` is empty or another such vector.

The live envelope adds `events` (date → rows of `slot` integer, `title` and `body` strings, and either `minute` or `at`), `quiet` (reminder settings), `minutesLabel`, `channelLabel` and `widget` (date → localized text). Android reads these while Flutter is stopped. [Projection code](../lib/features/khatmah/reminders.dart) derives these disposable fields again after changes.

| Related key | Logical value |
| --- | --- |
| `khatmah.history.v1` | List of individual JSON plan strings without envelopes. New-plan restart archives prior progress. |
| `reading.days` | List of historical dates. Streak is the consecutive union of dated credits in active and archived ledgers plus this list. Start with today if read, otherwise yesterday. Unknown dates never extend it. |
| `plan.paused` | Presence suspends credit and reminders. A date anchors the pause. |
| `khatmah.minimumSeconds`, `reading.adaptive`, `reading.confirm` | Integer 15/30/45/60/90/120 (30 default) and two booleans default false. |
| `reading.alerts.v1` | JSON with `style` Gentle/Balanced/Focused, nullable quiet minutes `from` and `to`, `routines` mapping string IDs 0–3 to minutes, nullable weekly `review` minute, `followUp` false and `easeBack` true by default. `worship.{prayer}` supplies optional minute delays. |
| `quran_current_page`, `quran_bookmark` | Physical page integers 1–604. Position and bookmarks are independent of credited IDs. |
| `quran_pages_read_today`, `quran_pages_read_month`, `plan.pages`, `plan.base` | Legacy lists of decimal ID strings. `quran_progress_date` and `quran_progress_month` scope day and month. `plan.start`, `schedule.days` and `quran_rounds_goal` mirror configuration. |
| `checklist.v1.{date}` | String list of prayer IDs, `taraweeh` and `dhikr` with legacy `task_*` compatibility values. [DailyChecklist](../lib/services/daily_checklist.dart) migrates matching-day labels only. This is a separate manual checklist. |

The derived reminder slot IDs are 0–4 for the five prayers, 5 for evening, 6–9 for routines, 10 for weekly review and 11 for follow-up. Keep these IDs stable across language changes.

## Journals, goals and study

These shapes apply to decoded values. [ReadingArchive](../lib/services/reading_archive.dart) defines the portable subset. A list means a list of strings unless explicitly marked as JSON.

| Key | Record and validation |
| --- | --- |
| `journal.{date}` | A set stored as a list. Valid flags are `fajr`, `dhuhr`, `asr`, `maghrib`, `isha`, `fast`, `charity`, `lesson`, `dua`, `paused`, `voluntary`, `makeup`. The charity flag is independent of monetary records. |
| `reflection.{timestamp}` | Microsecond-derived key, parser accepts 10–18 digits. Ordered list `[date, text, tags, QuranRefOrEmpty, HadithRefOrEmpty]`. [Editor](../lib/screens/reflections.dart) validates citations. |
| `local.v1.{scope}.{YYYY-MM}` | [Ledger](../lib/screens/local_goals.dart) scopes SAR and ETB for money, household and circle.1 through circle.3 for pages. Rows use `date\|amount` or `date\|type\|note\|amount`. Type is Sadaqah, Zakat or Service. Money is in hundredths, service uses zero. The editor removes pipe delimiters from notes. Parser permits up to 160 note characters and 1–10 amount digits. |
| Same ledger plus `.goal` | Integer 1–9,999,999,999 on import. `local.currency` stores the display selection separately. No card or transfer data model. |
| `circle.goal.{0..3}`, `circle.done.{0..3}` | Goal list starts with string 0 or surah 1–114 followed by 1–30 names up to 60 characters. Done is a list of IDs 1–604. Separate [circle-1 exchange](../lib/screens/circle_exchange.dart) sends `format`, `goal` and `done` through passphrase encryption and Base64. Its parser also checks distinct names and bounds against the actual assignment size. |
| `note.{S:A}`, `study.saved`, `review.queue`, `quran_highlighted_verses` | Verse note string up to 8,000 characters on import, then three lists of valid verse references. `review.date.{S:A}` stores a local due date separately. |
| `adhkar.saved`, `hadith.saved` | Adhkar entry IDs validated against the built library. Hadith references use zero-based book index and one-based local number `book:number` with book limits 7,277 / 7,459 / 1,896 / 42. |
| `seerah.note.{0..35}`, `seerah.review.{0..35}` | Note string up to 8,000 or `[date, step, outcome]`. Step string 0–4 selects 1/3/7/14/30 days, outcome read/again/remembered. |
| `seerah.group` | List of start and end chapter strings 0–35, inclusive and ordered, then 1–12 `name\|36-bit-mask` strings. Name nonblank, max 40. |
| `seerah.episodes`, `seerah.stars` | Distinct canonical strings 0–107. `seerah.episode` is an integer 0–107, `seerah.pace` 1/6/9, `seerah.last` an integer 0–9,999 on import. |
| `seerah.days`, `seerah.studyDays`, `seerah.saved`, `seerah.read`, `seerah.quiz`, `seerah.lessons`, `seerah.highlights` | First two are date lists. Remaining lists accept one or two 1–4 digit numeric components separated by a colon. Validate actual chapter and lesson membership before extending this format. |

## Islamic Library and streak records

Each value below except the two reminder choices is a JSON string with `version` 1. All are encrypted on Android. A reading or daily record that cannot be decoded is left as it is and reported. It is never replaced by an empty one, and it is left out of a new backup with a message. Unreadable `shelf.settings.v1` returns to the defaults, and an unreadable `streak.celebrated.v1` is worked out again from the daily records. [SavedValues](../lib/services/saved_values.dart) keeps showing the earlier value until storage accepts a new one.

| Key | Record |
| --- | --- |
| `streak.v1.{YYYY-MM}` | `days` by local date. Each has `done`, an object of activity names to completion references, and optional `listened` seconds, 0–86,400. |
| `streak.settings.v1` | `since`, `hidden`, reminder `times`, and dated changes to `tracking` and `protection`. |
| `streak.celebrated.v1` | The last celebrated date and earned badges, so a message is shown once. |
| `streak.reminders` | A list of the streak reminders that are on. This device only. |
| `shelf.v1.{edition}` | `places`, `done`, `bookmarks`, `highlights`, `notes` and `scores` by chapter or passage. |
| `shelf.settings.v1` | Chosen languages, editions, reading appearance and reference links. |
| `shelf.reminders` | Daily reading times by library area. This device only. |

Streak totals, freezes and milestones are worked out from the daily records. Library reminders use notification IDs 7600–7603. The streak uses one notification, ID 7700, with request codes 7700–7702.

Android keeps the reminder plan outside this encryption in its own `streak_reminders` preferences: `plan` (open dates, times and the reminder wording), `armed`, `last` and `posted`. It holds no activity names, counts or streak length. The open dates do show whether today is complete.

## Reminders and device state

[PerpetualDhikr](../lib/features/adhkar/perpetual.dart) encodes `dhikr.reminders.v1` as a single JSON string. Malformed settings load disabled. [DhikrReceiver](../android/app/src/main/kotlin/com/example/baraka30/DhikrReceiver.kt) can read the projection without a Flutter engine.

| Fields | Types and behavior |
| --- | --- |
| `enabled`, `friday`, `prayerQuiet`, `widgetPersonal` | Boolean, default false. Friday boost needs Salawat and valid windows. |
| `focus`, `hidePersonal`, `pauseUntil` | Two booleans default true. Pause is epoch milliseconds, default 0. |
| `start`, `end`, `interval` | Distinct minutes, defaults 420 and 1320. Start inclusive, end exclusive, may span midnight. Interval 15–1,440 minutes, default 60. |
| `delivery`, `channel`, `action` | banner (default), vibration or silent. Derived `baraka_dhikr_{delivery}` and localized action text. |
| `ids`, `favorites`, `library` | Arrays of selected and favorite IDs and object mapping personal IDs to trimmed phrases of 1–120 Unicode code points. At least one matching selected phrase. First custom ID `personal`, later IDs `personal.{microseconds}`. Old single `personal` text migrates when library is missing. |
| `cards`, `prayers`, `windows` | Selected cards contain `id`, `text`, `latin`, `note` and `meaning`. Optional arrays of prayer instants and Thursday/Friday Maghrib pairs in epoch milliseconds. The projection covers yesterday through day +370 and 54 weekly windows when enabled and calculable. |

`dhikr_delivery` tracks `day`, `count`, `day.{date}` JSON maps of phrase to count, `cursor`, `streak`, `last`, `lastAt`, `armed`, `nextId`, `snooze`, `snoozeId` and one-use action tokens. Per-phrase buckets retain seven dates on update. `personal.azkar.{session}` is a separate list of JSON strings encoding `[text, goalInt, date, tallyInt]`. Guided reading uses `adhkar.count.{key}` strings `day/count`, `adhkar.last.{category}`, `adhkar.day.{category}`. Tasbih uses `tasbih.set`, `tasbih.list` JSON targets and per-item counts.

Other local settings include `app_language_code`, `prayer.city` or `user_lat`/`user_lng` doubles and fix time, `prayer.method`, `prayer.hanafi`, `calendar.shift`, `calendar.firstWeekday`, `qibla.rooms.v1` (list of JSON `[name, landmark, turnDegrees]` with absolute turn ≤180), and `travel.{id}` counters. `suhoor_time`, `iftar_time`, `azkar.am.time` and `azkar.pm.time` are HH:mm. `prayer.alerts` and `azan.full` are prayer lists. `prayer.early` stores lead minutes. `azan.voice` and `azan.fajr` are voice IDs or URIs, `azan.volume` is 10–100, `azan.days` is a weekday mask, `azan.popup` and `azan.fade` are booleans, `azan.tone` selects device/chime/vibrate/silent. `listen.job` holds reciter, scope and number strings. `listen.wifi` controls dedicated downloads. None of these device settings are restored by a reading archive.

Listening stores `reader.listened`, `listen.offset`, a recent `listen.history` of up to 50 references, seconds in `listen.day.{date}` and `listen.total`, and `listen.goal`. Seerah also tracks a session in `seerah.session` and daily `seerah.routine` strings of the form `date|chapter|action`. These stay outside the archive.

## Backup and restore contract

[BackupScreen](../lib/screens/backup_screen.dart) exports UTF-8 JSON through [ReadingDocuments](../android/app/src/main/kotlin/com/example/baraka30/ReadingDocuments.kt). The following synthetic example shows how nested plan strings are escaped.

```json
{
  "format": "baraka30-reading-2",
  "records": {
    "quran_bookmark": 604,
    "study.saved": ["1:1"],
    "note.1:1": "Sample note",
    "journal.2026-12-16": ["fajr", "charity"],
    "local.v1.SAR.2026-12": ["2026-12-16|Sadaqah|Example|1250"],
    "khatmah.v1": "{\"plan\":{\"start\":\"2026-12-16\",\"rounds\":2,\"days\":30,\"first\":603,\"weights\":[1,1,1,1,1],\"pages\":{\"604\":\"2026-12-16\"},\"afterPrayer\":false,\"evening\":null},\"events\":{}}"
  }
}
```

**Exact record allowlist.** Each record is optional. Unknown record keys fail the parse. Names in braces below expand individually.

| Accepted keys | Additional constraints |
| --- | --- |
| `khatmah.v1`, `khatmah.history.v1` | String envelope and list of JSON plan strings. Active plan is sanitized on snapshot. On import all plans are parsed and re-encoded with prayer disabled and evening null. Events are discarded. Active plan overrides imported rounds, days and start mirrors. |
| `quran_bookmark`, `quran_current_page`, `schedule.days`, `quran_rounds_goal` | First three 1–604, rounds 1–30. `schedule.{rounds}.{days}.{index}` accepts three groups of 1–3 digits and a boolean. |
| `plan.{pages,base}`, `quran_pages_read_{today,month}` | Lists of numeric strings 1–18,120. |
| `plan.{start,paused}`, `quran_progress_date`, `quran_progress_month`, `reading.days` | Valid dates, month string or list of dates as appropriate. |
| `study.saved`, `review.queue`, `quran_highlighted_verses`, `adhkar.saved`, `note.{S:A}` | Verify membership in current verse or Adhkar sets. The four lists are bounded by the respective catalog and deduplicated. |
| `journal.{date}`, `reflection.{timestamp}`, `local.v1.{scope}.{month}` with optional `.goal`, `circle.{goal,done}.{0..3}`, `hadith.saved` | Shapes above. The general extra-list guard caps lists at 50,000 strings and each string at 10,000 characters before narrower checks. |
| `streak.v1.{YYYY-MM}`, `streak.{settings,celebrated}.v1`, `shelf.v1.{edition}`, `shelf.settings.v1` | Combined by date, passage or setting instead of being overwritten. When a backup replaces, its dates and choices win, and dates, places and marks found only on this device stay. Reminder delivery is left out. |
| `seerah.{saved,episodes,stars,read,quiz,days,studyDays,lessons,highlights,group,last,episode,pace}`, `seerah.{note,review}.{0..35}` | Study shapes above. |

Everything else is omitted, including authentication, coordinates, checklist records, custom reminders, native alarms, review due dates, audio and caches. A user export can include sensitive reflections, names and amounts.

**File protection.** The default `Baraka-reading.b30` requires Android API 26+ and a 12–256 character passphrase with confirmation on export. [VaultCipher](../android/app/src/main/java/com/example/baraka30/VaultCipher.java) uses PBKDF2-HMAC-SHA256, 600,000 iterations, 256-bit key and AES-GCM. The 32-byte authenticated header contains `42 33 30 01` in hex, 16 random salt bytes and a 12-byte IV. Ciphertext follows with a 16-byte tag. Total limit 8 MiB including overhead. Optional `Baraka-reading.json` is plaintext with no authenticity check. A cloud-backed picker can transfer either file. The passphrase is independent of the device key.

**Restore semantics**

1. When `private.journal` is enabled, authenticate first. Bound the input, decrypt if selected, validate all records, show counts and conflicts and require confirmation.
2. `baraka30-reading-1` merges additions. The four reference lists plus `reading.days`, the nine Seerah mark lists and `hadith.saved` are unioned. Other existing keys win, including existing ledgers and notes. `baraka30-reading-2` replaces supplied values. Absent keys survive except when an active plan or `plan.start` is supplied, in which case absent members of `khatmah.v1`, `plan.paused`, `plan.start`, `plan.base` and `plan.pages` are cleared.
3. `reading.restore.v1` stages prior values, using null for previously absent keys. Apply typed writes, then remove the log. On failure or interrupted startup, restore the old values and remove the log only after success. This is application rollback across preference writes.
4. After commit, [reloadAfterRestore](../lib/features/khatmah/store.dart) refreshes affected plans, rebuilds alerts using local delays and prior evening consent, and invalidates stale visits. `backup.history` records up to ten timestamp/count strings. A failure after commit can require reopening the app.

Optional `backup.auto` triggers snapshots at Android startup, pause or resume when at least 86,400,000 ms have elapsed. The three newest `snapshot.{13-digit-epoch-ms}` strings are retained after successful pruning. `backup.failed` records failure. This is opportunistic and device-bound. It cannot recover an uninstalled app.

## Safe migrations

Current compatibility logic lives in [KhatmahStore](../lib/features/khatmah/store.dart). Without a current plan, matching month records seed unknown-date IDs, matching day records supply today's dates, and an existing `plan.start` makes `plan.pages` authoritative while preserving known matching dates. Without that start, completed legacy schedule intervals can add undated credits. [ProgressResetService](../lib/services/progress_reset_service.dart) rolls daily and monthly compatibility lists separately. Never use a period reset to discard the active plan.

> **Actionable Findings & Recommendations**
>
> SharedPreferences caches can change before durable writes complete. Plan mirrors, restart history and the active key span multiple writes. A damaged protected value can stop startup, and a lost Keystore key cannot decrypt local snapshots. Preserve the original data, avoid automatic resets and provide a tested recovery path.

For the next breaking change, follow this protocol.

1. Freeze other writers, including native queue edits. Capture a protected pre-migration copy and schema marker. If space is insufficient, leave the prior version usable.
2. Read old and new schemas explicitly. Reject unsupported versions. Transform into a new namespace, retain stable book and verse identities, validate actual civil dates and enforce cross-field bounds. Keep unknown-date credits undated.
3. Reopen staged data from disk. Compare IDs, dates, counts, archive lengths, partial folios, streaks, next unread page, ledger totals and notes. Re-encrypt renamed protected keys using the new authenticated name.
4. Switch a durable version pointer only after successful validation. Coordinate the native readers in the same release. Rebuild reminders from device consent. Repeat on restart without duplicate credits or history.
5. Rehearse interruption before and after each write and downgrade-compatible recovery. Retain the prior copy until verified adoption. For growing ledgers, evaluate transactional storage with a small disposable native projection. Keep the [upgrade and backup tests](TESTING_AND_RELEASE_RUNBOOK.md#device-and-failure-matrix) as release gates.
