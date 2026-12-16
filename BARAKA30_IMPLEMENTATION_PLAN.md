# Baraka30 implementation plan

Prepared 13 December 2026 · Proposed work · Android and iOS first

Companion document — [Research, comparisons and sources](BARAKA30_RESEARCH.md)

**Release rule: keep any unverified religious material out of the app.** A working API, popular package, valid digital signature or correct Arabic rendering cannot establish religious authenticity. Each requires a different check. No process can guarantee zero mistakes. This plan requires evidence before publication, independent review and a way to correct mistakes after release.

All checkboxes are open. A listed source is a candidate. This document grants no content, software or release approvals. Phase numbers give the recommended order. Start rights requests, language review and device experiments in Phase 0 so that dependent work can be planned realistically.

## How to use this plan

1. Make one tracked work item for each checkbox. Record an owner, dependencies, affected platforms and languages, acceptance tests and a link to evidence. Split large items by feature and edition.
2. Build one complete user journey at a time. First test with controlled fixtures in a development build. Never put illustrative religious text, fictitious prayer times, placeholder Hadith or sample rulings in production.
3. Apply the shared gates below to **every phase**, including existing features, small updates, remote content, widgets, exports and translations. Where a check does not apply, document why.
4. A blocked resource stays unavailable. Independent features may proceed. Never fill a gap with a different work, fabricated citation, machine translation or generated religious answer.
5. Keep a release record for each build and content revision. Include what passed, what was withheld, known limitations, reviewers, rollback version and monitoring owner.

## Release gates for every feature

| Gate | Required evidence | Stop release when |
|---|---|---|
| Religious accuracy | Named qualified reviewer for the subject and independent second review of religious text, mappings, labels, rulings and claimed benefits. Record exact edition, reviewed revision, date and scope. | Attribution, wording, meaning, count, timing rule or context remains uncertain. |
| Language and presentation | Fluent reviewer plus subject specialist check meaning, pronunciation aids, typography, reading direction and final device output. Review truncation in notifications and shared cards too. | Text is missing, reversed, clipped, misleading or assigned to the wrong passage. |
| Rights | Written permission or applicable published terms captured for each edition, font, image, recording, translation and data feed. Record permitted display, storage, export, sharing, attribution, update and expiry conditions separately. | Intended use is unsupported, expired or ambiguous. |
| Software and API trust | Engineering reviewer verifies origin, exact dependency versions, endpoints, supported authentication, integrity, privacy, license and negative tests. | An unreviewed dependency, credential exposure, untrusted response or silent data substitution reaches a user. |
| Functional correctness | Automated tests, independent reference comparisons, physical-device results and recovery rehearsal. | A critical defect affects scripture, reminders, privacy, accessibility, payments or saved progress. |
| Ease of use | Observe first-time users completing the task in each supported language, including an older reader and someone with low digital confidence. | An essential task requires coaching, a hidden gesture or a permission with no understandable alternative. |

### One approval record per resource and revision

Track resources separately from application code. Use states **Proposed → Source checked → Rights cleared → Reviewed → Device checked → Released**. Allow **Quarantined** from any state. A changed text, mapping, audio file, renderer or source requires renewed checks for the affected scope. Record the following in the register.

| Field | What to record |
|---|---|
| Identity | Stable ID, type, language, author, publisher, translator, editor, reciter, teacher, edition, narration and abridgement where relevant |
| Provenance | Official source, acquisition date, source version, full reference, expected coverage, checksum and any transformations |
| Interpretation | Verse range, Hadith numbering system, grading authority, differences of opinion, applicable school or locality and review notes |
| Use | Terms link and dated copy, attribution, permitted uses, retention, refresh, withdrawal process and responsible contact |
| Approval | Named reviewers, roles, dates, approved digest, test results, supported language coverage, release and rollback IDs |

**Correction procedure.** Let someone report an issue from the exact page, verse, audio position, time or entry. Include its source and revision automatically. Ask before sending personal context. Triage credible critical reports immediately, suspend the affected item, verify against the named source, obtain fresh approval, distribute a signed correction and confirm it on devices. Keep a public corrections log without reporter details. Offline devices receive recalls on reconnection. Explain this limitation. Restore an older version only if approved, permitted and unaffected. Never silently replace a disputed item.

## Phase 0 — Audit and prove feasibility

**Outcome:** Know which existing features can be preserved and which resources can actually ship.

- [ ] Inventory [bundled religious data](lib/data/), inline text and counters, [language strings](lib/services/app_language.dart), fonts, reminders, Ramadan tips, [reader](lib/screens/quran_screen.dart), local caches, remote APIs, audio and fallback logic. Check legacy content against the same standards as new imports. Quarantine unverified content in the next release while preserving private user data.
- [ ] Capture baseline screenshots, reading positions, highlights, downloads, goals, vibration settings and checklist history. Run existing tests. Create synthetic upgrade fixtures from each supported storage format and a reversible migration plan.
- [ ] Review [pubspec.yaml](pubspec.yaml), [pubspec.lock](pubspec.lock), all indirect packages, native plugins, build tools and new services. Document official publisher and repository, release history, permissions, maintenance, licenses, security advisories and integrity checks. Pin reviewed builds, produce a dependency inventory in CI, block unexpected changes and test upgrades before merging. Apply the same review to replacements.
- [ ] Maintain a register of approved API hosts, endpoints, owners, data sent, required credentials, rate limits, formats, storage terms and fallbacks. Use provider-supported authentication and least privilege. Keep confidential keys on a controlled server. Public feeds still require origin and content checks. Use HTTPS, validate redirects, schema, language, IDs, bounds and completeness. Test timeout, revocation, malformed data, unexpected languages, partial responses and provider outages.
- [ ] Separate importer, reviewer and publisher roles. Stage external content, compare revisions and publish only approved records through a signed manifest with individual file hashes where terms permit. Verify against a trusted public key before activation. A checksum computed solely from a fresh download cannot authenticate its origin.
- [ ] Prototype one authentic printed page with interactive highlights, one grouped Ibn Kathir passage, one sourced morning dhikr, one Amharic passage and one dated prayer alert on each platform. Check actual provider access and device behavior before committing to a full collection.

**Exit test:** An unsigned or altered import fails safely. A reviewer can trace every prototype item to its edition. A failed upgrade restores the test user's last known good state. List unresolved permissions explicitly.

### Initial source review queue

| Candidate or existing integration | Required decision before use |
|---|---|
| [Quran Foundation](https://api-docs.quran.com/docs/tutorials/faq/) and [API updates](https://api-docs.quran.foundation/docs/updates/) | Verify current endpoints, credentials, edition, credit, image and font permissions, eligible Content Sync resources and refresh deadlines. Do not build an offline library from ordinary API calls. Test expiry, corrections and disconnected use per resource. |
| [Quran.com commentary example](https://quran.com/al-kawthar/2/tafsirs/en-tafisr-ibn-kathir) and [Tafsir API](https://api-docs.quran.com/docs/content_apis_versioned/4.0.0/list-ayah-tafsirs/) | Confirm exact Arabic and English works, grouped verse coverage and offline permissions separately. A complete authorized Amharic Ibn Kathir edition remains unconfirmed. |
| [QuranEnc Amharic edition](https://quranenc.com/en/browse/amharic_sadiq/3-1) and [existing translation catalog](lib/services/offline_quran_service.dart) | Verify each translation independently, including existing English, Urdu, French and Somali options. Preserve wording, attribution, version and footnotes. Implement required updates and correction reporting. |
| [HadeethEnc Amharic](https://hadeethenc.com/am/home), named editions of Hisnul Muslim and primary Hadith collections | Establish rights, exact scope, authentication and numbering. Never assume one feed contains every requested book or that all reports share one grade. |
| Existing EveryAyah audio, new reciters, Adhan, lectures and pronunciation recordings | Verify speaker, original publisher, recording rights, ordering, audio alignment, completeness and download permission for each set. |
| Existing Quran, Adhan, Hijri, location, timezone, notification and audio libraries | Independently test content and algorithms against approved reference material. Confirm native permissions and supported platforms. An installed dependency has no automatic approval. |
| Mosque schedules, calendars, prices, map and halal listings | Record authority, region, effective dates, accuracy checks and update owner. Mark manual entries and stale information clearly. |

## Phase 1 — Simple navigation, accessibility and safe storage

**Depends on Phase 0.** Make the first useful action easy without registration.

- [ ] Replace the [four-tab shell](lib/main.dart) with **Home · Quran · Prayer · Azkar · More**. Keep Planner in More and on the Home goal card. Preserve existing links. Provide Back, readable labels and a consistent help action. Avoid icon-only essential actions.
- [ ] Offer language, optional city and optional downloads in a skippable setup. Ask for location or notifications only when someone activates that feature. Offer manual city search and a settings shortcut after denial. Explain what will work offline.
- [ ] Build a calm Home screen with next prayer, resume reading and relevant Azkar. Add optional shortcuts for audio, Qibla, Hadith, calendar, duas, Tafsir, daily learning and worship. Allow pin, hide, reorder and reset. Adapt suggestions to time, Friday, travel and Ramadan without marking tasks complete.
- [ ] Use deep emerald, restrained gold, warm paper, high-contrast dark and AMOLED themes. Test subtle decoration and reduced motion. Provide simple mode, large controls, adjustable Arabic and translation sizes, left-handed use, screen-reader labels, logical focus, RTL and Ethiopic font support. Validate at 200% text size. Offer accessible text alongside fixed pages.
- [ ] Centralize persistent IDs and separate user records from replaceable content. Use a versioned transactional local database for histories, notes and download indexes. Keep simple preferences separately. Preserve existing progress on migration. Never identify a task by its translated label.
- [ ] Build shared download controls with understandable sizes, space check, Wi-Fi only, low-data option, pause, resume, cancel, repair, delete, retry and clear offline availability. Verify complete files before atomic activation. Keep prior permitted copies during failed updates. Never delete notes when removing content.

**Exit test:** A new user can skip permissions, select Amharic, find the old planner and resume reading. A returning user retains history through an update, interrupted download and language change.

## Phase 2 — Printed Madinah Mushaf and accessible reading

- [ ] Deliver one approved 604-page Hafs Madinah edition. Preserve original calligraphy, exact positions, 15-line standard pages, special opening pages, borders, headings, Bismillah, ayah numbers, stopping signs, Juz, Hizb, Rubʿ and Sajdah markers. Preserve the edition's own marks. Treat colored Tajweed and IndoPak as separately reviewed options.
- [ ] Fit each original page proportionally. Use matching edition-specific ayah regions for selection and highlighting. Transform regions together with page zoom, pan and rotation. Preserve the [flowing reader](lib/screens/quran_screen.dart) for large text, spoken navigation and translation.
- [ ] Offer single page, two-page landscape or tablet, continuous scroll, right-to-left turns, gentle slide, optional book turn and instant transition. Include pinch zoom, visible zoom controls, full screen, optional keep-awake and opt-in volume navigation with accessible alternatives. Check contrast on original, white, sepia, night and AMOLED backgrounds.
- [ ] Provide Surah, Juz, Hizb, page and exact verse navigation. A visible **Ayah actions** button mirrors long press. Offer play, repeat, translation, Tafsir, word study, memorization, highlight, bookmark, note and permitted sharing. Keep separate last-read, listened, studied and memorized positions.

**Exit test:** Compare all page IDs, boundaries and verse mappings against an independent approved reference. Review all rendered pages, including Surah transitions and opening pages. Test first and last words of lines, multi-line highlights, zoom and rotation. A lookup must leave the Khatmah marker unchanged.

## Phase 3 — Quran meaning, Ibn Kathir and deep study

- [ ] Switch among Mushaf, Translation, Study, Listen and Hifz at the same verse as modes become available. Offer Amharic and English meanings in a bottom panel with expandable footnotes and full-page reading. Always display language and translator. Preserve approved existing languages.
- [ ] Provide a separate **Tafsir Ibn Kathir** reader. Verify Arabic edition and identify English **Ibn Kathir (Abridged)** accurately. Preserve original commentary, quotations, headings, context, narrator references, footnotes and grouped passages. Never replace commentary with a verse translation. Offer available editions by name when a requested language is unavailable.
- [ ] Link verified citations to the relevant passage or Hadith with one-step return. Add previous and next commentary, text size, search, independent bookmarks, notes, study goals, reminders, weekly revision and permitted downloads. Keep personal reflections visually separate.
- [ ] After independent approval add As-Sa'di, Al-Muyassar, At-Tabari and Al-Qurtubi, with side-by-side or stacked comparison. Identify reviewed Amharic, Arabic and English audio lessons by teacher, book and coverage. Offer Surah navigation, offline audio and resume.
- [ ] Add word pronunciation, word-by-word meaning, Arabic root, lemma, grammar, verb form and reviewed Tajweed explanations. Keep scholarly disagreements attributed. Include historical context only where sourced.

**Exit test:** Opening 108:2 correctly displays the approved commentary covering 108:1–3 once. Switching languages or losing connectivity cannot mislabel a translation as Tafsir. Following a reference returns to the same paragraph and Mushaf line.

## Phase 4 — Azkar, Tasbih and duas

- [ ] Keep the [existing Tasbih counter](lib/screens/dhikr_screen.dart) accessible. Add Morning, Evening, After Salah, After Adhan, Before Prayer, Before Sleep and Waking Up. Suggest the relevant collection while allowing either daily session anytime. Include a dedicated Friday or seasonal item only with approved evidence.
- [ ] Verify candidate entries such as Ayatul Kursi, Al-Ikhlas, Al-Falaq, An-Nas, Sayyidul Istighfar, protection duas, Salawat and Istighfar by occasion. Check exact wording, variant, source, count and claimed virtue independently. Do not infer a prescribed number for general dhikr. Distinguish personal Tasbih targets.
- [ ] Offer Arabic with harakat, reviewed English and Amharic meanings, optional English transliteration and Amharic pronunciation guides, recitation audio, source, grading authority and verified benefits. Explain pronunciation limits and offer slow audio. Make secondary information expandable.
- [ ] Provide focus and full-list modes, a large count button, optional full-card counting, undo, previous, next, optional automatic advance, haptics, optional volume controls, left-handed layout, keep-awake, reset confirmation and a calm completion screen. Avoid interpreting a scroll or audio tap as a count.
- [ ] Save each tap locally. Resume individual entries after interruption. Track morning and evening separately by local date, show Start or Continue on Home, synchronize both with the existing combined checklist and retain manual corrections. Offer configurable reminders that skip completed sessions. Test midnight and travel without erasing history.
- [ ] Organize daily and Quranic duas by eating, home, family, children, marriage, study, forgiveness, guidance, provision, debt, illness, visiting the sick, travel, worship and pilgrimage. Offer optional browsing by sadness, worry, fear, anger, grief, loneliness, gratitude and hope. Match by reviewed relevance without inventing promises or storing mood history.
- [ ] Include favorites, personal duas, search, listen-pause-repeat, slow playback and learning stages from meaning to recall. Label Learning, Practicing and Memorized privately. Share permitted cards with source, intact Arabic and meaning, preview and explicit confirmation.

**Exit test:** Finish a session one-handed, undo an accidental tap, restart offline and finish the other collection. Confirm one checklist update, no duplicate reminder and no lost progress the following day.

## Phase 5 — Prayer, Adhan, Qibla and local mosques

- [ ] Move calculations out of [Home](lib/screens/home_screen.dart) into one dated service shared by Home, timetable, widgets, fasting and [alerts](lib/services/notification_service.dart). Display five prayers, sunrise separately, active location, next prayer countdown, monthly timetable and tomorrow's Fajr after Isha. Handle location timezone, travel, daylight saving, high latitudes and unavailable results explicitly.
- [ ] Preserve existing calculation choices until the user changes them. Offer clear local recommendations only when verified. Support calculation methods, standard and Hanafi Asr, manual offsets, GPS, saved cities, home and travel profiles. Show how each adjustment changes today's times before saving. Include reviewed Duha, last third of the night and Tahajjud windows with method explanations.
- [ ] Separate calculated prayer start, local Adhan and congregational Iqamah. Add mosque favorites, manual schedules, multiple Jumu'ah times, dates, directions, expiry and reminder settings. Later add authorized live timetables, mosque announcements and updates. Flag stale feeds and label calculated fallback. Never invent an Iqamah.
- [ ] Schedule dated notifications per prayer with full Adhan where supported, distinct Fajr recording, voice previews, short sound, vibration, silent or off, custom advance reminders, quiet hours, stop action and post-prayer Azkar. Include optional Friday and Al-Kahf reminders. Avoid duplicates with fasting alerts and respect device settings.
- [ ] Build a plain-language **Test my reminder** screen with next scheduled time, permission state, sound preview and recovery steps. Rebuild schedules after relevant clock, city, permission or settings changes and reboot where supported. Handle [Android exact alarm restrictions](https://developer.android.com/about/versions/14/changes/schedule-exact-alarms) and [Apple sound limits](https://developer.apple.com/documentation/usernotifications/unnotificationsound). Use a short alert and tap-to-play full recording when needed. Never promise playback the device cannot deliver.
- [ ] Compute Qibla from approved coordinates. Display bearing, distance, compass confidence, alignment vibration and calibration guidance. Include map and static direction alternatives. Explain unreliable sensors and avoid a misleading aligned state.

**Exit test:** Compare a month in Addis Ababa and Riyadh with agreed reference schedules and document every discrepancy. Include high-latitude, DST, midnight, travel and offline cases. Test Android and iPhone locked, muted, restarted, in power saving and with permissions denied. Verify Qibla independently across locations.

## Phase 6 — Listening, Hifz and unified search

- [ ] Build one audio player for multiple reciters, gapless playback where supported, verse highlighting, mini-player, headphones, background and lock-screen controls, previous and next, playback speed, playlists, sleep timer and resumable listening. Pause appropriately for calls, disconnected headphones and Adhan. Offer optional alternating Arabic and authorized translated audio.
- [ ] Support individual ayah, Surah, Juz and full reciter downloads where permitted. Check missing files, Bismillah handling, ordering and timings. Allow a repeated ayah or range with 3, 5, 10 or custom repeats and adjustable pauses.
- [ ] In Hifz, hide words or whole ayahs while preserving positions and optionally markers. Offer first-word hints, gradual reveal, missing-word practice, recite from memory, local recording, playback and delete. Require explicit microphone consent. Add difficult-ayah flags, daily lesson, previous lesson, revision queue, teacher and student practice, manual mistakes and private reports.
- [ ] Build offline search for Quran, translations, commentary, Hadith, Azkar, lessons and saved items. Search Arabic without harakat using a separate index. Never change displayed scripture. Support Amharic and English, numeric verse and page queries, filters, exact results and distinct reviewed topic matches. Include a useful no-results screen and clear search history.
- [ ] Provide movable reading pins and permanent named folders with rename, reorder, move, delete, restore, highlights, optional colors with text labels and independent history. Support private reflections, important Hadith, duas, memorization lists and questions for a scholar.

**Exit test:** Switch reciters mid-session, repeat across page boundaries, pause for a call and resume offline. Hidden words must stay hidden during playback. Recover a deleted folder and confirm that searches leave the reading marker unchanged.

## Phase 7 — Hadith, Amharic and Islamic learning

- [ ] Begin with individually verified Hadith and explanations. Evaluate complete editions of Bukhari, Muslim, Abu Dawud, At-Tirmidhi, An-Nasa'i, Ibn Majah, Riyad As-Salihin and An-Nawawi's Forty. Show actual coverage. Include Arabic, reviewed translations, narrator, book, number, grading and authority, commentary, related reports, topic search, favorites and memorization.
- [ ] Review daily Ayah, Hadith, Sunnah, dua and short lesson selections in context. Expand the 99 Names with attributed enumeration, pronunciation, audio, meanings, references, learning progress and quizzes. Review answers and explanations separately.
- [ ] Build short guided lessons for new Muslims and children. Cover Arabic alphabet, Quran reading, Tajweed, Seerah, Prophets, Wudu, Ghusl, Salah, Janazah, Istikhara, Ramadan and pilgrimage. Use reviewed illustrations, audio, repeatable steps and quizzes. Identify legitimate differences of practice and refer personal questions to qualified scholars.
- [ ] Complete Amharic across setup, settings, errors, notifications, downloads, search and accessibility. Track interface and religious-content coverage separately. Pilot Ethiopian time alongside international time with clear morning and evening labels. Keep the underlying schedule unchanged. Offer local city names, Arabic UI and language fallback by explicit choice.

**Exit test:** A fluent reader finds a Hadith in Amharic, checks its attribution, listens to a lesson offline and identifies its teacher. Test ambiguous references, unavailable editions and clock conversions across midnight. No empty or incorrectly labeled language appears.

## Phase 8 — Planner, Ramadan and calendars

- [ ] Keep [Planner](lib/screens/planner_screen.dart) accessible year-round. Support 7, 15, 29, 30, 60, 90 and custom days, multiple rounds, flexible daily goals and prayer-based reading. Divide remaining pages using whole-page quotas and remainder allocation. Preview redistribution after missed days. Never count navigation alone as reading.
- [ ] Provide a tappable 604-page completion map with text labels for read, in progress and unread. Preserve historical rounds, manual corrections and partial progress. Separate worship completion from reading in [progress reset](lib/services/progress_reset_service.dart).
- [ ] Offer Gregorian, Hijri and Ethiopian calendars, local moon-sighting adjustments, events, Eid, Ramadan countdown, Monday and Thursday, White Days, Arafah and Ashura reminders. Mark estimated dates and distinguish local authority announcements. Let users choose dates and reminders explicitly.
- [ ] Optional Ramadan mode brings Suhoor, Fajr, Iftar, countdowns, fasting journal, daily intention reminder, Taraweeh, charity, Khatmah, last ten nights, Laylatul Qadr reminders, Zakat al-Fitr information and reflections forward. Show custom alarms separately from prayer boundaries. Preserve year-round progress when Ramadan ends.
- [ ] Add voluntary and missed fasting records with private edits, pause and local-only defaults. Do not infer personal obligations from a missing checkmark.

**Exit test:** Simulate 29- and 30-day months, missed days, a changed local date, multiple rounds and transitions out of Ramadan. Each full round totals exactly 604 pages. Confirm there is only one intended alert per event.

## Phase 9 — Private habits, widgets, backup and accessibility

- [ ] Make tracking optional for prayers, Azkar, Quran, fasting, charity, learning and custom habits. Include weekly and monthly views, personal goals, reminders, optional excused or paused days without requiring a reason, and private journals. Avoid shame, competitive rankings and spiritual scores.
- [ ] Offer Android and iOS widgets for next prayer, Azkar and continue reading. Tap directly into the correct session. Provide privacy controls for lock-screen text and an explicit stale state. Never reveal sensitive notes by default.
- [ ] Add app lock and optional biometric unlock, encrypted local export, import preview, duplicate handling, recovery instructions and complete personal data deletion. Offer optional encrypted synchronization only after a privacy and recovery review. Keep recordings and worship data local by default. Exclude restricted third-party assets from backups.
- [ ] Test a simplified interface, screen readers, voice-assisted navigation, high contrast, reduced motion, large type, right-to-left layouts, low-memory phones and slow connections. Keep all common actions available without speech, sound, color or precise tapping.

**Exit test:** Restore on a second device, interrupt a restore and verify recovery. Test wrong credentials, denied permissions, private widget previews, offline edits and intentional deletion. A beginner can recover a bookmark without technical help.

## Phase 10 — Zakat, charity, travel and pilgrimage

- [ ] Provide an optional reviewed calculator for cash, gold, silver, savings, business inventory and debt. Show currency, units, Nisab basis, dates, cited scholarly method, valuation source, freshness, manual price entry and editable assumptions before results. Include annual reminders and locally sourced Zakat al-Fitr information. Withhold unsupported calculations and refer complex cases for specialist advice.
- [ ] Offer local Sadaqah goals, Ramadan charity plans and a private ledger. Keep payment processing outside this scope. Do not request bank credentials.
- [ ] Provide reviewed Hajj and Umrah steps, illustrated offline checklists, duas, Tawaf and Sa'i counters with undo and resume, multilingual help and links to [official Nusuk services](https://www.nusuk.sa/en/service/umrah-permit/). Keep optional emergency details, hotel and meeting points private.
- [ ] Add destination schedules, travel duas, timezone conversion, reviewed traveler prayer guidance, nearby mosques and directions. Show halal certification only with named authority, scope and validity. Clearly separate unverified listings. Never infer certification from location or reviews.

**Exit test:** Independent subject specialists verify worked calculator examples, conflicting methods, expired prices and pilgrimage content. Users can recover a count after closing the app and access saved travel information offline.

## Phase 11 — Families, local partners and more languages

- [ ] Offer optional local child profiles, short Surahs, alphabet practice, audio lessons, age-appropriate quizzes, parent-managed plans and voluntary family reading goals. Keep profiles separate. Avoid public rankings, chat, advertising and default sharing. Review consent and child privacy before any network feature.
- [ ] Pilot authorized mosque feeds, reviewed Ethiopian audio lessons and additional reciters. Validate identities, geographic coverage, correction contacts and withdrawal procedures. Keep manual schedules available.
- [ ] Add Afaan Oromo, Tigrinya and Somali through native-language review. Track translated screens, books, audio, search and alerts independently. Continue supporting existing approved translation options even when a full interface is unavailable.

**Exit test:** Verify profile isolation, parental controls, correct audio attribution, unavailable-language behavior and fallback when a partner stops updating.

## Phase 12 — Optional assisted practice

- [ ] Evaluate recitation-based verse lookup, automatic following, possible memorization mistakes and personalized revision independently. Start with local matching and voluntary practice. Require opt-in for recording or remote processing, clear retention controls and easy deletion.
- [ ] Test consented samples with qualified teachers across accents, ages, background noise and supported narrations. Evaluate false corrections and missed mistakes separately. Agree acceptance limits before evaluation. Show uncertainty and allow correction. Keep manual recall and teacher review available.
- [ ] Do not produce automated fatwas, religious verdicts, invented quotations, AI-authored Ibn Kathir, or definitive judgments of recitation. Withhold any model that cannot meet the agreed limits.

**Exit test:** A user can decline microphone access, finish practice manually, correct an incorrect suggestion and delete recordings. Independent review confirms the tool cannot overwrite authoritative text or private teacher assessments.

## Release sequence and final acceptance

| Milestone | Scope | Evidence needed |
|---|---|---|
| Internal prototype | Phases 0–1 and representative experiments | Source register, restored upgrade fixture, real device demonstrations and signed review records |
| Daily companion pilot | Phases 2–5 plus essential playback, resume and search from Phase 6 | Approved pages, commentary, meanings, Azkar, usable offline content and tested schedules |
| Study and seasonal release | Phases 6–9 | Reviewed learning resources, exact plan totals, independent histories and successful backup recovery |
| Specialist additions | Phases 10–12, separately enabled | Subject-specific approval and user tests for each feature. A blocked addition never delays unrelated approved corrections. |

### Seven-day pilot before public rollout

Recruit consenting Amharic and English readers, older adults, beginners, memorizing students, travelers and users of lower-cost phones. Include Android and iPhone, at least one day offline and one test after restarting. Repeat each relevant journey in every newly supported language. Use test accounts and simulated schedules for edge cases. Never require disclosure of personal worship.

| Day | Ask the participant to do this unaided |
|---|---|
| 1 | Choose a language and city without GPS, understand the next prayer, test an alert and change one sound. |
| 2 | Find an ayah on the printed page, zoom, read the meaning, distinguish it from Ibn Kathir and return to the same line. |
| 3 | Complete morning and evening Azkar, correct a mistaken count and resume after closing. |
| 4 | Go offline, find a downloaded passage, play audio, revise a range and locate an approved source. |
| 5 | Change city, distinguish Adhan from Iqamah, find Qibla without a reliable compass and correct a reminder. |
| 6 | Adjust a reading plan, find a saved note, restore a backup and report an incorrect test entry in a sandbox. |
| 7 | Explain what still required another app, which steps felt confusing and which suggestions should be hidden. |

Record task completion, mistakes, recovery, requests for help and other-app reasons by language and device. Set a proposed minimum of 90% unaided completion per core task and investigate every failure. No percentage overrides an unresolved critical safety, religious accuracy, accessibility or privacy issue. Repeat failed tasks after fixes. Publish sample sizes and limitations internally.

### Checklist for each release and subsequent update

- [ ] Run Flutter analysis, unit, widget, integration, content comparison, accessible layout and upgrade tests. Verify notifications, orientation, background playback and screen readers on actual devices. Include slow connections, limited storage and no network.
- [ ] Verify all production assets and remotely enabled features against the approved register. Confirm sources, credits, language labels, download rights, corrections and effective dates. Disable unsupported combinations.
- [ ] Check the signed build, dependency changes, permissions, privacy disclosures, data deletion and rollback rehearsal. Confirm there are no placeholder values or private credentials.
- [ ] Record engineering, content, language and release sign-off. For sensitive features also obtain the relevant specialist approval. Release gradually and pause on credible critical reports.
- [ ] Assign owners to review provider changes, advisories, expiring permissions and corrections on an ongoing schedule. Check before each release and sooner where provider terms require it. Monitor failures without collecting personal worship histories.

**First work item:** Build the Phase 0 register for the existing app and identify the named reviewers. Do not mark anything authenticated until its evidence is recorded.
