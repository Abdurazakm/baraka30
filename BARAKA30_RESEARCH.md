# Baraka30 product research and release plan

13 December 2026 · Recommendations for discussion · No application changes

## What would make Baraka30 sufficient?

Someone should be able to spend a week using only Baraka30 for daily prayer, Quran reading, listening, remembrance and study, including a day with no internet. They should be able to tell where a prayer time or religious explanation came from. Keep core worship free of ads and account requirements. Offer an optional way to support the app outside worship screens.

This is a review of publisher materials, developer documentation, selected public reviews and the current Flutter project. It does not establish app popularity rankings, scholarly approval, local mosque coverage or real-device reliability. The proposed tests below address those gaps.

## What to borrow and what to improve

| Reference | Strength | Decision for Baraka30 |
|---|---|---|
| [Quran for Android](https://android.quran.com/) and [Quran.com iOS](https://apps.apple.com/us/app/quran-by-quran-com-%D9%82%D8%B1%D8%A2%D9%86/id1118663303) | Madani pages, highlighted audio and edition choice | Start with one verified 604-page Madinah Hafs edition. Use matching ayah coordinates. Scale the whole page and preserve line endings. |
| [Ayah](https://play.google.com/store/apps/details?id=com.ayah) | Fast navigation, uninterrupted listening and a moving reading marker | Keep last read, last listened, last studied and permanent favorites independent. Looking up a verse should leave the Khatmah marker alone. |
| [Greentech](https://gtaf.org/apps/quran/) | Commentary, word analysis, pins and collections | A long press opens translation, commentary, audio and notes at the same passage. Show source and language beside each item. |
| [Tarteel](https://support.tarteel.ai/en/articles/12414416-hide-ayahs) | Hidden verses with visible markers | Offer manual reveal, range repeat and a revision queue offline. Evaluate speech recognition separately with teachers and consent. |
| [Muslim Pro](https://helpdesk.muslimpro.com/help/en/articles/verified-prayer-times-in-muslim-pro) and [MAWAQIT](https://www.mawaqit.net/) | Local adjustments and mosque-published schedules | Separate calculated time, local adhan and iqamah. Show which source is active, last update and expiry. Start with manual entry. Verify partners and coverage before offering live feeds. |
| [Pillars](https://thepillarsapp.com/privacy) and [Athan](https://www.islamicfinder.org/news/unlocking-new-athan-app-feature-for-muslimahs/amp/) | Privacy and flexible tracking | Manual city without GPS, local-only history by default, optional pause without giving a reason. No public worship scores. |
| [Life With Allah](https://lifewithallah.com/wp-content/uploads/2024/06/LwA-MyRamadanCompanion-2025-ONLINE-v.pdf#page=134) | Audio, pronunciation and meanings for adhkar | Include one-handed counts, undo, resume, source, reviewed repetitions and separate morning and evening progress. |
| [Ethiopian Muslim tools](https://play.google.com/store/apps/details?id=com.kabomark.islamic.Amharic.islamic_tools) and [Amharic audio lessons](https://play.google.com/store/apps/details?id=com.amir.abishuja) | Local-language tools and downloadable teaching | Prioritize Amharic onboarding, search, alerts and source labels. Pilot Ethiopian clock display alongside conventional time. Verify the subject and teacher of every audio series. |

Individual reviews describe an [ad obscuring prayer times](https://play.google.com/store/apps/details?hl=en&id=com.bitsmedia.android.muslimpro) and [difficulty managing bookmark tags](https://play.google.com/store/apps/details?hl=en-US&id=com.quran.labs.androidquran). These are examples, not prevalence estimates. Test that alerts and prayer times remain visible, and users can create, rename, move, delete and restore saved items without losing their place.

## One connected experience

Use **Home · Quran · Prayer · Azkar · More**. Keep the existing Planner visible through the Home goal and More. Show next prayer, continue reading and current Azkar on Home. Let people rearrange or hide the rest. Offer large text, screen-reader labels, RTL handling, dark mode and a reflowable accessible reading alternative.

1. **Before Fajr** — Show the chosen city, date, next prayer and notification status. After Isha show tomorrow's Fajr. If a local timetable has expired, show that clearly and label any calculated fallback.
2. **After prayer** — Open post-prayer Azkar or the exact next Quran passage. Keep prayer and reading completion independent. Never mark worship completed just because a screen opened.
3. **During study** — Long-press an ayah, read the Amharic meaning, open Ibn Kathir in an available language, inspect a referenced verse and return to the original line. Save a private note without modifying the published text.
4. **On the move** — Keep saved home and travel cities. Confirm changes before replacing mosque settings. Show Qibla bearing with a sensor warning or static direction when the compass is unavailable.
5. **During Ramadan** — Use the same daily schedule for fasting reminders and prayer. Show custom Suhoor reminders separately from Fajr. Offer a 29- or 30-day Khatmah, adjustable Hijri date and missed-fast log. After Ramadan retain the reading position and history.

## Content and distribution decisions

| Resource | Evidence and next action |
|---|---|
| Printed pages | [Quran Foundation FAQ](https://api-docs.quran.com/docs/tutorials/faq/) allows integrated use of qualifying API or documented CDN images and fonts subject to developer account and attribution conditions. Verify edition, endpoint, coordinates and applicable terms together. Do not assume an open-source reader grants asset rights. |
| Ibn Kathir | [Quran.com example](https://quran.com/al-kawthar/2/tafsirs/en-tafisr-ibn-kathir) covers 108:1–3 in one passage. Label the English edition **Ibn Kathir (Abridged)**. Preserve headings, quotations, footnotes and verse ranges. Verify Arabic edition and coverage independently. Do not silently substitute translation, summaries or another commentary. |
| Offline commentary | Check the [resource API](https://api-docs.quran.com/docs/content_apis_versioned/4.0.0/list-ayah-tafsirs/) and [storage terms](https://api-docs.quran.com/docs/tutorials/faq/). For resources available via Content Sync use that route, refresh at least every seven days when connectivity permits and apply updates. Ordinary API caching is generally limited to a week. Verify the specific edition before promising offline coverage. Keep confidential credentials off devices. |
| Amharic Quran meaning | [QuranEnc Muhammad Sadiq edition](https://quranenc.com/en/browse/amharic_sadiq/3-1) has publication conditions including unchanged content, publisher and source, version, corrections and updates. Preserve footnotes and review all terms. This is a translation of meanings. |
| Amharic Tafsir | A complete, authorized Amharic Ibn Kathir edition remains unverified. Seek a named publisher or scholar partner. Identify local lessons by teacher, work, language, coverage and permission. Never attribute an independent lecture to Ibn Kathir without evidence. |
| Hadith and Azkar | [HadeethEnc Amharic](https://hadeethenc.com/am/home) offers downloadable data including SQLite under its terms. Check coverage and rights. Record collection, number, grading source where available, commentary and reviewer. Verify dhikr wording, occasion, repetition and stated benefits individually. |
| Audio | Treat every recording separately. Confirm playback and download permissions, reciter, verse numbering and file integrity. Preserve original credits. |

Maintain a content register with source URL, title, edition, language, translator, version, usage terms, review status and checksum. Offer error reporting by exact passage, keep corrections auditable and retain the last valid download if an update fails. Keep user annotations outside content updates.

## Delivery order and release checks

### 1. Prove the three highest-risk features early

- Compare printed pages 1, 2, 3, a mid-page Surah transition and 604 against the same edition. Check zoom, rotation, selection and audio highlighting. Validate page and ayah coverage across the entire edition before release.
- Prototype prayer scheduling on a physical Android phone and iPhone. [Android exact alarm access](https://developer.android.com/about/versions/14/changes/schedule-exact-alarms) may be denied. [Apple notification sounds](https://developer.apple.com/documentation/usernotifications/unnotificationsound) must be under 30 seconds. Provide a short alert with tap-to-play full Adhan where necessary. Display the next scheduled alert and a test button. Test denied permission, reboot, timezone changes and battery restrictions.
- Demonstrate one real grouped Ibn Kathir passage, source attribution, language fallback, return to Mushaf and permitted offline behavior. Confirm content rights before scaling.

### 2. Release a daily companion

- Build Morning, Evening, After Salah and Tasbih using existing counter preferences. Keep the other daily checklist items intact. Test undo, interrupted sessions, date rollover and independent completion.
- Offer five daily prayers, sunrise labeled separately, Qibla, calculation method, Asr option, per-prayer offsets, manual city, per-prayer sound and optional Iqamah. Compare a month against agreed local schedules in Addis Ababa and Riyadh. Investigate each unexplained difference.
- Deliver printed reading, accessible text, Amharic and English meanings, Ibn Kathir where confirmed, search, bookmarks and recitation. Test airplane mode, interrupted downloads, low storage, background audio and restoration after restart.

### 3. Extend study and seasonal use

Add Hifz practice, word analysis, Hadith and dua search, sleep and waking Azkar, private notebook export, flexible Khatmah, Ramadan mode, Hijri and Ethiopian calendar options, Jumu'ah schedules and widgets. Add reviewed beginner guides, Zakat assumptions and calculation options, and travel or pilgrimage checklists. Link to [Nusuk](https://www.nusuk.sa/en/service/umrah-permit/) for official permit services.

### 4. Expand only with evidence

Pilot mosque partnerships, reviewed Amharic lessons, Oromo and Tigrinya, family learning and optional encrypted sync. Defer public social feeds, automated fatwas, unverified halal listings and automated recitation grading. Each requires ongoing moderation, specialist validation or independent data quality work.

## Current code and migration

- [Navigation](lib/main.dart) currently exposes Home, Dhikr, Quran and Planner. Preserve saved routes, goals and preferences when reorganizing.
- [Home](lib/screens/home_screen.dart) uses Muslim World League and Shafi settings. Extract a shared dated prayer schedule so widgets, alerts and the screen always agree.
- [Notifications](lib/services/notification_service.dart) currently initialize Android and schedule fixed daily Suhoor and Iftar reminders. Add dated prayer scheduling and iOS initialization, plus safe cancellation of superseded alerts.
- [Quran reader](lib/screens/quran_screen.dart) builds flowing Arabic text. Retain it for accessibility and study. Add a fixed-page renderer tied to edition and verse identifiers.
- [Offline service](lib/services/offline_quran_service.dart) already references QuranEnc and EveryAyah. Audit each dataset independently before expanding downloads.
- [Progress reset](lib/services/progress_reset_service.dart) combines prayer and reading labels. Separate stable identifiers from localized labels. Ensure the plan allocates exactly 604 pages per round and keeps old history.

## How to know when it is enough

Run a voluntary seven-day diary pilot with Amharic and English readers, people who memorize, travelers, new learners and users of older phones. Include a day offline. Ask which other Islamic app they opened, for what task, and why. Record reasons without collecting worship logs or precise locations. Separately test notification delivery with consent. Suggested release goals are zero unresolved critical text or page errors, no lost progress in migration tests, and at least 90% of participants completing all core tasks unaided. Report sample size and device coverage. Treat official services and personal scholarly consultations separately from missing app features.
