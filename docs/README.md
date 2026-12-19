# Baraka engineering handbook

[Project home](../README.md) · Android working tree reviewed 17 December 2026 · `1.0.1+1009`

Baraka helps people build a daily rhythm of worship. A reader can divide a Khatmah across prayers, resume a page, study its meaning, follow local prayer times, practise Adhkar and keep a private journal. Hadith, Seerah, listening and household goals support the same routine. The core reading and planning experience uses packaged content and device storage.

> **Actionable Findings & Recommendations**
>
> **Hold publication.** The production flavor requires an independent upload key. Review and trust records and remote approvals are still empty. The separate Baraka Test APK uses a local debug signer and its own storage. Resolve the [release gates](TESTING_AND_RELEASE_RUNBOOK.md#release-gates) before distribution. A successful development build does not establish rights, religious accuracy or Play eligibility.

## Where to start

| Question | Document | Evidence to bring to review |
| --- | --- | --- |
| How does a settled page change an alarm? | [Architecture and dependencies](ARCHITECTURE.md) | Reader state, quota calculation, native queues and all locked packages |
| What survives an outage or an edition withdrawal? | [Sources and resilience](EXTERNAL_SOURCES_AND_RESILIENCE.md) | Request templates, local originals, rights gaps and recovery plan |
| What crosses the device boundary? | [Security and Google Play](SECURITY_AND_PLAY_STORE_COMPLIANCE.md) | Permissions, privacy decisions and Data safety worksheet |
| What survives an update or restore? | [Data models and storage](DATA_MODELS_AND_STORAGE.md) | Key formats, protection, archive allowlist and migration invariants |
| How is a library book published, and how does the streak count? | [Islamic Library and streak](ISLAMIC_LIBRARY_AND_STREAK.md) | Permissions, three reviewers, source register and counting rules |
| How do we qualify and ship a build? | [Testing and release](TESTING_AND_RELEASE_RUNBOOK.md) | Reproducible checks, device tests, signing, staged rollout and recovery |

## System boundaries

```mermaid
flowchart TB
  subgraph app["Baraka on Android"]
    UI["MaterialApp / AppShell / readers"] --> State["Widget state, controllers and notifiers"]
    State --> Plan["KhatmahStore and prayer calculations"]
    State --> Data["Quran, study, books and audio repositories"]
    Data --> Bundle["Flutter assets and vendored Quran"]
    Data --> Files["Private files and verified caches"]
    State --> Prefs["SharedPreferences / selective PrivateStore encryption"]
    Plan --> Prefs
    State --> Notify["NotificationService and native bridges"]
    Plan --> Notify
    Prefs --> Native["Android receivers, widgets and services"]
    Notify --> Native
  end
  Data -->|"Allowed HTTPS reads"| Remote["EveryAyah, QuranEnc, jsDelivr, GitHub, Quran.com"]
  Native --> OS["AlarmManager, channels and media session"]
  UI --> Device["Location, compass, camera, Android authentication"]
  UI -->|"User actions"| Handoff["Recognizer, TTS engine, browser, file picker and share targets"]
```

There is no Baraka account server, push backend or cloud sync client in the inspected app. Network access depends on the selected feature and build mode. Device services and user-selected apps have their own data handling. The [source inventory](EXTERNAL_SOURCES_AND_RESILIENCE.md) separates these paths from developer-only imports.

## Evidence and scope

This is a review of the files on disk, including uncommitted work. It covers [Dart](../lib/), [Android](../android/app/src/), [assets](../assets/), the [local package](../third_party/quran_flutter/), [build inputs](../pubspec.yaml), [tests](../test/) and [audit tooling](../tool/). Other platform runners are present. The release conclusions apply to Android. [Prior review notes](../audit/README.md) describe earlier snapshots. Use the current implementation and the signed candidate for final decisions.

The runbook records what actually ran. Physical-device behavior, a signed release manifest, provider traffic and independent editorial or rights approvals remain unverified. Update these pages with each material change to content, permissions, data handling or release gates.
