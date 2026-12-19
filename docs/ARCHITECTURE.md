# Architecture and codebase map

[Handbook](README.md) · [Storage contracts](DATA_MODELS_AND_STORAGE.md) · [Provider inventory](EXTERNAL_SOURCES_AND_RESILIENCE.md)

## Startup and state ownership

1. [main.dart](../lib/main.dart) binds Flutter and installs [PrivateStore](../lib/services/reading_privacy.dart) before opening the legacy SharedPreferences singleton. Startup replays an interrupted restore before evaluating setup. A failed open offers retry with a preferences reload. Preserve the installed data when diagnosing startup.
2. Setup status, appearance and language are read locally. Locale date formatting, `Quran.initialize()` and `PrayerPlaces.load()` run concurrently. The city loader has six built-in defaults. A city dataset failure allows limited operation. Quran initialization failure reaches the startup error UI.
3. Android snapshot observation starts. Dhikr and location changes can refresh schedules. `BarakaApp` uses localized Material widgets, application-level error handlers, a language controller and a rounds `ValueNotifier<int>`. Most screens own transient `State`, futures, controllers and listeners. SharedPreferences and service instances connect features. There is no app-wide Bloc, Riverpod or router package.
4. `AppShell` observes lifecycle and handles setup, renewal and native launch actions. Its `IndexedStack` keeps Home, Quran, Prayer, Adhkar and More mounted. The Quran tab controls its own navigation display. Inactive readers must explicitly stop credit. Named routes are `/reminders`, `/azkar`, `/dhikr`, `/quran` and `/planner`. Detail screens use imperative `Navigator` pushes, `MaterialPageRoute` and sheets. A Khatmah launch resolves the current first unread page, so a stale notification cannot designate a completed page as the next goal.

## Ownership map

Paths below start at [lib/](../lib/) unless marked otherwise.

| Area | Entry points and data owners | Important boundary |
| --- | --- | --- |
| Shell and discovery | `main.dart`, `appearance.dart`, `screens/{setup_screen,home_screen,more_screen,feature_tour}.dart`, `widgets/home_shortcuts.dart` | `services/{app_language,interface_languages,interface_locale,interface_text,language_catalog}.dart` and generated labels handle the interface. Translation selection is independent. |
| Quran | [quran_screen.dart](../lib/screens/quran_screen.dart), `widgets/{madani_page,edition_page,passage_view,reader_overlay}.dart`, `screens/{focus_reader,page_map,quran_search,verse_note}.dart` | Page images, selectable hit areas and separately parsed Arabic and meanings. `services/quran_finder.dart` searches a local normalized index. |
| Tafsir and learning | [tafsir](../lib/tafsir/), `screens/{study_screen,study_tafsir,word_study,study_notebook,recall}.dart`, `services/{study_index,study_lessons,practice_schedule}.dart` | `TafsirRepository` validates and persists, the controller coordinates editions and parallel lookups, models interpret passages and citations. |
| Plan and tracking | `screens/planner_screen.dart`, [features/khatmah](../lib/features/khatmah/), `services/{khatmah,reading_targets,progress_reset_service}.dart` | `KhatmahStore` is a ChangeNotifier reused per preferences object via Expando. Its serialized writes own the active ledger. Legacy monthly quotas and daily checklist values are separate. |
| Audio and downloads | `screens/{listening_screen,downloads_screen,recitation_downloads_screen,study_downloads}.dart`, `services/{listening,recitation_downloads,offline_quran_service,offline_books}.dart` | Flutter downloads bytes, verifies and plays them. Native media controls, foreground status and Wi-Fi checks live in `ListeningService.kt`. |
| Adhkar and Tasbih | [features/adhkar](../lib/features/adhkar/), `screens/{azkar_screen,personal_azkar,dhikr_screen,tasbih_sets}.dart`, `data/{fitrahive.g,tasbih}.dart` | Guided counts, personal sessions and rotating Perpetual Dhikr reminders have distinct storage and actions. |
| Prayer, Qibla and dates | `screens/{prayer_screen,prayer_alerts,alarm_check,qibla_screen,qibla_rooms,calendar_screen}.dart`, `services/{places,prayer_schedule,azan,qibla,qibla_room,baraka_calendar,ethiopian_date}.dart` | Foreground fix or offline city, local astronomical calculations, timezone database, sensors and optional camera. |
| Hadith and history | `screens/{hadith_library,hadith_reader,library_search,seerah_hub,seerah_reader,seerah_series,seerah_tools}.dart`, `services/hadith_search.dart`, `services/seerah_*.dart` | Four local books with edition-specific identifiers. Stories, episodes, evidence, prompts and progress are distinct. Web-based study citations have a separate numbering system. |
| Islamic Library and streak | [features/library](../lib/features/library/), [features/streak](../lib/features/streak/) | The library opens only approved editions from its own catalog and store. `StreakStore` follows saved completions and never changes the records it reads. See the [guide](ISLAMIC_LIBRARY_AND_STREAK.md). |
| Personal tools | `screens/{journal_gate,journal_screen,reflections,local_goals,circle,circle_exchange,backup_screen,source_status}.dart` | Device authentication, household and charity logs, manual encrypted exchange and selective restore. No payment processor. |

At the root, [third_party](../third_party/) carries the local Quran fork, [assets](../assets/) holds data and artwork, [test](../test/) has Flutter coverage, [tool](../tool/) holds importers and verification scripts, [audit](../audit/) retains evidence, and [.github/workflows](../.github/workflows/) runs review gates. `ios/`, `macos/`, `linux/`, `windows/` and `web/` contain other runners. `build/` and `.dart_tool/` are generated state.

## From page movement to a Salah reminder

```mermaid
flowchart TD
  A["PageView changes page"] --> B["Update visit ID and eligible resume position"]
  B --> C{"Decoded, current, visible and settled?"}
  C -->|No| X["Cancel dwell and wait"]
  X --> C
  C -->|Yes| D["Run uninterrupted timer and optional confirmation"]
  D --> E{"creditVisit rechecks plan, round, time and pause"}
  E -->|Stale| X
  E -->|Valid| F["Mark absolute ID in candidate local ledger"]
  F --> G["Recalculate target, outstanding prayer shares and widget"]
  P["City or GPS, method, offsets and quiet hours"] --> H
  G --> H["Project eligible future slots"]
  H --> I["Write plan and events together to khatmah.v1"]
  I -->|Write failed| J["Report storage failure and avoid native sync"]
  I -->|Saved| K["Publish state and request Android sync"]
  K --> L["KhatmahReceiver selects one alarm"]
  K -->|Denied or failed| M["Keep credit and flag reminder unavailable"]
  L --> N["Recheck due slot, post and arm next"]
```

[Page changes](../lib/screens/quran_screen.dart) change focus. Reading credit comes from [ReadingDwell](../lib/features/khatmah/dwell.dart), not distance scrolled. In the scan reader, motion, a hidden route, another tab, open drawer, browsing, active audio or selection can prevent credit. The default is 30 uninterrupted seconds. Adaptive mode can raise the floor to half the measured median after five samples across three dates, capped at 120 seconds. Optional confirmation requires an explicit tap. Switching pages in a spread starts a separate visit. [Text reflow](../lib/features/khatmah/text_reader.dart) can use 610 Indo-Pak boundaries. All overlapping folios must qualify for the corresponding Madani credit. Listening time alone earns no pages.

[Plan arithmetic](../lib/features/khatmah/plan.dart) uses absolute IDs through `604 × rounds`. For two rounds starting at 603, the sequence is 603, 604, 605 … 1208. ID 605 displays page 1. The earliest gap determines the active round. Default daily target is `ceil((remaining + creditedToday) / clamp(daysLeft, 1, days))`. A new 30-day plan gives 21 pages on day one. After six credits, 15 are still due and the target stays 21. If nothing else is read, day two starts at `ceil(598 / 29) = 21`. [Rhythm](../lib/features/khatmah/rhythm.dart) can cap an individual date, weight free days or reserve catch-up amounts. Largest remainders distribute the target across five weights. Credits satisfy shares in prayer order.

[Store._commit](../lib/features/khatmah/store.dart) computes the projection before the durable write. Android uses `compute` for more than 45 days, 500 credited pages or three rounds. [Reminder generation](../lib/features/khatmah/reminders.dart) assumes no more reading until the next update. Prayer slots require calculated times and enabled delays. Routines and evening checks use device minutes. Completed, paused, rest and quiet periods suppress work. An optional follow-up is 45 minutes later within the date. The native queue enforces a 90-minute grace window and 20-minute ordinary spacing.

## Fetch, validation and offline reads

```mermaid
flowchart TD
  R["Feature requests a specific resource"] --> T{"Source class"}
  T -->|Packaged| A["Use local text or verified working copy"]
  A -->|Copy missing or invalid| B["Read packaged original, verify scan"]
  T -->|Remote| C{"Build and review policy permit ID?"}
  C -->|No| U["Show unavailable or offer separate local edition"]
  C -->|Yes| D{"Usable validated memory or disk entry?"}
  D -->|Yes| V["Display or play"]
  D -->|No| E{"Fetch requested and allowed?"}
  E -->|No| U
  E -->|Yes| F["HTTPS GET with time and size limits"]
  F --> G{"Status, structure, identity and applicable digest valid?"}
  G -->|No or offline| U
  G -->|Yes| H["Stage, reread, validate and rename"]
  H -->|Saved| V
  H -->|Storage failure| J["Report unsaved or fail required download"]
```

Explicit refresh can bypass a cached read. Downloaded translations have a separate selection and never silently replace a missing verse with another edition. See [actual per-feature request order](EXTERNAL_SOURCES_AND_RESILIENCE.md#actual-read-order).

## Android boundary

Automatic page tracking is distinct from the reader following the current audio verse. The inspected scan reader has no continuous hands-free scrolling credit mechanism. The display can move with playback without satisfying the dwell test.

[Manifest](../android/app/src/main/AndroidManifest.xml) components use [Kotlin](../android/app/src/main/kotlin/com/example/baraka30/) and [Java](../android/app/src/main/java/com/example/baraka30/). `MainActivity.kt` connects Flutter to native APIs. [NotificationService](../lib/services/notification_service.dart) initializes the local timezone and plugin, restores saved preferences and renews projections. Delivery has several owners.

| Owner | Responsibility |
| --- | --- |
| Flutter local notifications | Inexact idle-compatible reminders, including ordinary Salah and early notices, worship, listening and study. Standard prayer events span up to seven days. |
| `AzanBridge / AzanReceiver / AzanService / AzanPlayer / AzanActivity` | Up to 30 days of full calls, next alarm and backup, playback, optional lock-screen UI. `AlarmHealth` tracks delivery. |
| `KhatmahReceiver / KhatmahQueue / KhatmahWidget` | Recheck the shared plan, snooze, resume and display today's assignment. |
| `StreakReceiver / StreakQueue` | One alarm for the next optional streak reminder. Rechecks the saved plan at delivery. |
| `DhikrReceiver / DhikrSchedule / DhikrWidget` | One inexact rotating alarm with quiet, snooze, focus and count-token handling. `AdhkarWidget` and `PrayerWidget` are additional home surfaces. |
| Other bridges | `CompassStream` and `QiblaCamera`, `PracticeVoice`, `ReadingTools`, `ReadingDocuments`, `VaultCipher`, `JournalAuth` and `SeerahRecordings` handle sensors, speech, files and privacy. |

## Dependency audit

[pubspec.yaml](../pubspec.yaml) requires Dart `^3.10.7`. [pubspec.lock](../pubspec.lock) resolves 101 packages, 17 direct runtime, four direct development and 80 transitive. SDK entries use placeholder versions. The inspected SDK is Flutter 3.38.6 with Dart 3.10.7.

| Direct dependency | Declared | Locked | Purpose |
| --- | --- | --- | --- |
| flutter | SDK | 0.0.0 | UI, platform channels and asset loading |
| adhan | ^2.0.0+1 | 2.0.0+1 | Prayer times and bearing |
| flutter_localizations | SDK | 0.0.0 | Localized Flutter controls |
| intl | ^0.20.2 | 0.20.2 | Locale-aware dates and formatting |
| cupertino_icons | ^1.0.8 | 1.0.8 | Cupertino icon font dependency, verify actual glyph use |
| shared_preferences | ^2.3.2 | 2.5.4 | Legacy key/value data |
| shared_preferences_platform_interface | ^2.4.0 | 2.4.1 | Intercept storage for PrivateStore |
| flutter_local_notifications | ^17.2.3 | 17.2.4 | Permissions, channels and scheduled notifications |
| timezone | ^0.9.4 | 0.9.4 | IANA zone database and zoned instants |
| flutter_timezone | ^3.0.1 | 3.0.1 | Device timezone identifier |
| quran_flutter | path `third_party/quran_flutter` | 1.0.3 | Local Arabic, translations and verse metadata |
| hijri | ^3.0.0 | 3.0.0 | Hijri conversions |
| audioplayers | ^6.1.0 | 6.5.1 | Playback of validated audio and local files |
| http | ^1.2.2 | 1.6.0 | Streamed GET requests |
| crypto | 3.0.7 | 3.0.7 | SHA-256 content checks |
| path_provider | ^2.1.4 | 2.1.5 | Support and documents directories |
| geolocator | ^13.0.1 | 13.0.4 | Foreground device location |
| flutter_test (dev) | SDK | 0.0.0 | Unit and widget testing |
| flutter_lints (dev) | ^6.0.0 | 6.0.0 | Analyzer rules |
| flutter_launcher_icons (dev) | ^0.14.1 | 0.14.4 | Generate platform icon assets |
| flutter_native_splash (dev) | ^2.4.4 | 2.4.7 | Generate launch resources |

### Transitive lock inventory

These include tooling and other platforms. A lock entry alone does not demonstrate Android runtime activity.

| Function | Packages and versions |
| --- | --- |
| Playback adapters | audioplayers_android 5.2.1, audioplayers_darwin 6.3.0, audioplayers_linux 4.2.1, audioplayers_platform_interface 7.1.1, audioplayers_web 5.1.1, audioplayers_windows 4.2.1 |
| Location adapters | geolocator_android 4.6.2, geolocator_apple 2.3.13, geolocator_platform_interface 4.2.6, geolocator_web 4.1.3, geolocator_windows 0.2.5 |
| Preferences adapters | shared_preferences_android 2.4.20, shared_preferences_foundation 2.5.6, shared_preferences_linux 2.4.1, shared_preferences_web 2.4.3, shared_preferences_windows 2.4.1 |
| Directory adapters | path_provider_android 2.2.22, path_provider_foundation 2.6.0, path_provider_linux 2.2.1, path_provider_platform_interface 2.1.2, path_provider_windows 2.3.0 |
| Notification and plugin infrastructure | flutter_local_notifications_linux 4.0.1, flutter_local_notifications_platform_interface 7.2.0, plugin_platform_interface 2.1.8, flutter_web_plugins 0.0.0, dbus 0.7.12, xdg_directories 1.1.0 |
| SDK, rendering and data structures | sky_engine 0.0.0, material_color_utilities 0.11.1, vector_math 2.2.0, characters 1.4.0, collection 1.19.1, fixnum 1.1.1, meta 1.17.0, typed_data 1.4.0, uuid 4.5.2 |
| Native build and interop | code_assets 1.0.0, ffi 2.1.5, hooks 1.0.1, native_toolchain_c 0.17.4, objective_c 9.3.0, posix 6.0.3 |
| File and asset tools | archive 4.0.9, file 7.0.1, glob 2.1.3, image 4.8.0, path 1.9.1, platform 3.1.6, universal_io 2.3.1 |
| Parsing, web and serialization | checked_yaml 2.0.4, csslib 1.0.2, html 0.15.6, http_parser 4.1.2, json_annotation 4.11.0, petitparser 7.0.1, source_span 1.10.2, string_scanner 1.4.1, web 1.1.1, xml 6.6.1, yaml 3.1.3 |
| Concurrency, time and streams | async 2.13.0, clock 1.1.2, stream_channel 2.1.4, synchronized 3.4.0 |
| CLI, diagnostics and versions | ansicolor 2.0.3, args 2.7.0, cli_util 0.4.2, logging 1.3.0, pub_semver 2.2.0, stack_trace 1.12.1, term_glyph 1.2.2, vm_service 15.0.2 |
| Test and analysis | boolean_selector 2.1.2, fake_async 1.3.3, leak_tracker 11.0.2, leak_tracker_flutter_testing 3.0.10, leak_tracker_testing 3.0.2, lints 6.1.0, matcher 0.12.17, test_api 0.7.7 |

> **Actionable Findings & Recommendations**
>
> The [recorded native inventory](../audit/android-runtime.json) lists 94 modules per variant, including Play services location 21.2.0. Regenerate it against the candidate and reconcile it with package notices and the merged manifest. The [review register](../audit/register.json) includes the vendored package and verifies its tree digest against the origin report. Refresh the candidate after edits, then arrange independent review. Preserve the Android preference names and JSON contracts during any storage refactor. See the [migration protocol](DATA_MODELS_AND_STORAGE.md#safe-migrations).
