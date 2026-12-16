# Companion preview review · 15 December 2026

## Limits on use

Internal Android preview. All religious text, labels, audio, timetables and new Amharic strings remain review candidates. Keep real personal information out of preview builds. Automated checks establish structural behavior only. No credentials or independent signatures were generated.

## Prayer, travel and date evidence

The offline directory is adapted from [GeoNames](https://www.geonames.org/export/) under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Attribution is included on the prayer settings page. Coordinates are representative points for a town or city. Saved GPS represents a previous foreground fix and follows the phone's zone. Travel requires explicitly changing the location. Do not rely on a saved home location while away.

The [import script](../tool/import_places.py) reads data only from the pinned [geonamescache 3.0.2 wheel](https://pypi.org/project/geonamescache/3.0.2/#files). Put that wheel at build/geo.whl to reproduce the two assets. It verifies the archive hash, retains the MIT notice, selects the cities15000 database, projects coordinates and named zones, orders by population and appends region identifiers to distinguish repeated names. The asset contains 34,006 rows. Its SHA-256 is `f5f8eedab302dac99361cef0b36d5b2167a3764d2ab6fec07364855d68cca33a`. Only zones resolved by the bundled time-zone database appear in search. The six historic city preferences remain supported.

[Adhan for Dart](https://pub.dev/packages/adhan/versions/2.0.0+1) computes UTC instants with the selected date, calculation method and Asr preference. The display converts the event instant using the chosen city's time-zone rules. Seven calculation presets are available. Other methods need separate work, including local Ramadan rules. Unsupported solar schedules must remain unavailable. An optional [Ethiopian clock](https://tools.et/resources/calendar-info) displays alongside the normal prayer clock. Its six-hour numbering adjustment has no effect on actual alerts. The calendar treats the Ethiopian civil date separately from estimated Hijri dates.

The compass uses [Android rotation vectors](https://developer.android.com/reference/android/hardware/SensorManager) and [magnetic declination](https://developer.android.com/reference/android/hardware/GeomagneticField) at the selected coordinates with zero assumed altitude. Test orientation, interference, accuracy reporting, missing sensors, heading wraparound, compass cancellation, model age and proximity to Makkah. Confirm true-north bearings independently. No device orientation is transmitted. A wrong city can produce a wrong arrow.

Prayer notifications are opt-in. They use a seven-day rolling window of inexact notifications with one lead time and per-prayer switches. Reopen the app weekly. Changing location, Asr or method renews the queue. Confirm local schedules, permission denial and revocation, time-zone changes, reboot, battery saving, interruptions and duplicate suppression on hardware. Full Adhan audio, exact delivery and reliable unattended renewal are outside this preview.

## Study and personal sessions

The [offline library](ADHKAR.md) retains the complete chapter and alternative readings. The personal checklist and guided counters remain independently editable. Completion of either source for each of morning and evening can contribute to one Home checkmark. Undo reverses an automatic checkmark only. A manually marked session should survive a change to a guided count. Continuous playback is optional in the morning and evening views. Listening never increments a counter. Verify all sequences, entry boundaries, variant choices, translations, repeat settings and pronunciation with reviewers. Do not treat skipping an item as fulfilling it.

Library search indexes Quran text, available bundled meanings, adhkar and downloaded commentary chapters. Two optional English commentary sections, Bukhari 65 and Muslim 56, use the [existing study repository](../lib/tafsir/README.md). They do not comprise complete Hadith collections. Cache-only search must never contact an upstream server. Review citations, rights, numbering, edition coverage and withdrawn resources. No downloaded English report may be relabeled as a verified Amharic edition. Typed practice hints reveal original words on request and give no pronunciation assessment.

## Reading archive

Android 8 or later. The [Android file picker](https://developer.android.com/training/data-storage/shared/documents-files) lets users choose a provider, including a possible cloud provider. Only the selected encrypted archive is written. The allowlist covers the Quran page bookmark, verse notes, saved references, review queue, highlights and Adhkar favorites. Restore only adds missing items and retains local entries. A local rollback record is staged before merging and recovered on startup. Test interruption, insufficient space, corrupt inputs, duplicate conflicts, wrong credentials and cross-device restore on synthetic data.

[Android cryptography guidance](https://developer.android.com/privacy-and-security/cryptography) and [OWASP key derivation guidance](https://cheatsheetseries.owasp.org/cheatsheets/Password_Storage_Cheat_Sheet.html) inform the archive format. Version 1 uses PBKDF2-HMAC-SHA-256 with 600,000 iterations, a random 16-byte salt, a 256-bit AES key, GCM with random 12-byte IV and 128-bit tag. The header is authenticated. Maximum file size is 8 MiB. The passphrase is not persisted and cannot be recovered. The local app preference store, temporary restore log and live memory do not gain at-rest encryption from this feature. Device lock, secure local database, independent security review and complete data erasure remain outstanding.

The travel checklist is personal logistics. The household groups are mutually separate ledgers on a shared device, with no login or access boundary. They do not provide private profiles. No payment processing, Zakat ruling, identity tracking or microphone grading is included.
