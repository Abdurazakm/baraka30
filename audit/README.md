# Phase 0 audit · 14 December 2026

**Release blocked.** No religious, language, rights or production approver has signed. This is an engineering review of the current repository. Keep development builds internal. The tag workflow is a check, not a deployment lock on builds made outside it.

See the [implementation update](../IMPLEMENTATION_STATUS.md) for subsequent mitigations and outstanding gates. The findings below describe the initial audit.

## Findings and decisions

| Area | Evidence and outstanding work |
|---|---|
| App entries | [Register](register.json) indexes 26 Hadith entries, 26 duas across English and Amharic, four Quran excerpts, four Names, 33 preset dhikr choices and one Custom control. The candidate links are research leads assigned by order. Match each language to its source independently before accepting. Verify exact wording, partial quotations, variants, counts, context, grading and edition rights. Review incomplete phrases in Dhikr and wording differences such as the additional adjective in the second dua. |
| Other surfaces | File fingerprints include inline Arabic, Quran reader, daily cards, localized tips and workbench drafts, font, notifications, widgets, translations, dates and prayer logic. These surfaces still require line-by-line review. Verify the Uthmanic font license, embedded text attribution, Bismillah handling, Amharic fallback notice, prayer method, calendar assumptions and the actual displayed glyphs. |
| Bundled Quran | [Dataset report](datasets.json) compares 44 files from [quran_flutter 1.0.3](https://pub.dev/packages/quran_flutter/versions/1.0.3) against [Tanzil metadata](https://tanzil.net/res/text/metadata/quran-data.xml). All 6,236 identifiers per file were in order. This does not compare wording. Amharic 11:82 has an extra numeric field, Chinese 11:29 and Spanish 16:13 have extra separators and Kurdish 108:3 is empty. The package parser reads the third field. [App guard](../lib/services/translation_review.dart) withholds those four readings. The original package remains unchanged. Obtain corrected, attributed editions and repeat independent comparison before removing guards. |
| APIs and storage | [Services](services.json) and [probe results](origins.json). All five configured [QuranEnc](https://quranenc.com/en/browse/amharic_sadiq/) sample requests plus prospective Amharic returned 403 in this environment. Confirm permitted client access and inspect edition/version, verse order and footnotes. [EveryAyah](https://www.everyayah.com/recitations_ayat.html) sample 001001 had a plausible MP3 header only. No downloaded audio or translation is approved. Streaming and legacy offline_quran files are outside the build signature. Existing offline downloads need staged validation, timeout, redirect, response-size, wrong-language, replay, interrupted-write and corruption tests before release. Separate the downloaded edition from bundled selection and handle cache misses explicitly. |
| Dependencies | [Origin checks](origins.json) matched registry SHA-256, archive and local files for 96 hosted packages. Four SDK components are separate. Flutter 3.38.6, Dart 3.10.7. Local outdated output listed 79 packages without a current advisory flag. Repeat for complete coverage. Review publishers, current advisories, native artifacts, licenses, merged permissions, Gradle distribution checksum, platform registrants and iOS dependency resolution separately. A registry match establishes consistency only. Android release debug signing was removed. Provision a production identity separately. |
| Baseline | Initial smoke test failed to compile because the language controller was missing. [Widget fixture](../test/widget_test.dart) now uses synthetic reading position, highlights, bookmark, goals, vibration and download preference. Native audio channels are simulated. Screenshots under build/phase0-tab-0.png through tab-3.png are local test artifacts, not physical-device or typography approval. No private user data was migrated. |
| Feasibility | The internal reader uses 604 fixed Madani 1405 pages. Distribution rights and visual review for this edition, grouped [Ibn Kathir 108:1–3](https://quran.com/al-kawthar/2/tafsirs/en-tafisr-ibn-kathir), sourced morning dhikr, independently reviewed Amharic passage and dated physical Android and iPhone alerts remain open. Verify [provider terms](https://api-docs.quran.com/docs/tutorials/faq/) before copying data. No physical mobile target was attached. |

## Additional local checks on 15 December

`python tool/page_integrity.py` derives the page and quarter fingerprints in [page-reference.json](page-reference.json) directly from the locally retained Tanzil XML after checking its existing SHA-256. Normal CI needs only the fingerprints. Review any fingerprint change against the original metadata. The register checks the page assigned to each verse, each division start, and bounds for all selection rectangles. It cannot establish wording, precise glyph alignment, legal permissions or religious approval.

Unlisted recordings and translation files are blocked in preview and release builds. This applies to network and old cached resources. Existing user files remain in place. Review records now require distinct names for the two reviewers and language reviewer, ISO calendar dates and nonempty text evidence. Identity checks and independently provisioned signatures remain required.

## Reproduce locally

Use a clean checkout, the reviewed Flutter toolchain, Python 3 and OpenSSL. Commands below assume Windows and the default Pub cache, or set PUB_CACHE explicitly. Keep the initially captured reports for comparison. Online probes refresh local evidence and must be reviewed again.

```text
flutter pub get --enforce-lockfile
flutter test --no-pub --dart-define=CAPTURE_BASELINE=true
flutter analyze --no-pub
python tool/check_origins.py
python tool/check_datasets.py
python tool/test_phase0.py
python tool/phase0.py check
python tool/phase0.py release
```

After inspecting every change, regenerate the unsigned candidate with `python tool/phase0.py snapshot`. The snapshot is a review request. It cannot sign or publish. New code or datasets require new evidence. Protect the workflow, trust anchors, tooling and release branch independently. Require a successful release job before distribution.

## Controlled review

- The importer prepares a candidate with source/version, intended use, data digest, corrections contact, rights document, coverage and limitations. Preserve original evidence privately where redistribution is restricted.
- Record each decision in reviews.json by item ID with sha256, reference, edition, rights, reviewer, secondReviewer, languageReviewer, date, evidence and state. Record independent signed reports for services, datasets, file-level review and engineering evidence. Never erase malformed-row findings to pass review.
- After verifying identities out of band, provision SHA-256 fingerprints of public PEM files in trusted.json for scholar, second_review, language, rights, engineering and publisher. Each independently signs the exact register.json bytes with SHA-256. Store only public role.pem and detached role.sig files in signatures/. Never commit private keys. Empty trust configuration deliberately fails release. Test keys are temporary and never trusted.
- During migration, preserve old preferences and legacy files untouched until a staged copy passes ID, count and digest checks. Reopen, verify and switch atomically. On interruption restore the previous approved pointer and verify reading history, checklists and settings. This migration and recovery exercise is still pending. Never roll back to revoked content.
- For an error, quarantine the affected revision, suspend distribution, document the report without private data, obtain independent correction and retest. Device-side signed update delivery and recall handling are still required. Existing installed copies cannot be recalled by this repository check.

## Madani 1405 review

The [importer](../tool/import_madani.py) checks the page boundaries against the fingerprinted Tanzil reference, compares both coordinate databases and checks every image and line rectangle. The [evidence and reproduction steps](../IMPLEMENTATION_STATUS.md#madani-reader-evidence) identify the original provider. Review entries madani.1405.1 through madani.1405.604 bind each image hash and its line rectangles to the source archives. Compare each page with a known reference printing, including all marks, chapter headings and division signs. Exercise verse selection across line breaks and page edges. Record differences before approval. A hash comparison cannot assess the religious accuracy of a page.

The merged Android debug manifest requests internet, notifications, coarse and precise location, boot completion and vibration, plus the app-scoped dynamic receiver permission. The exported components observed were MainActivity and the AndroidX profile installer receiver protected by android.permission.DUMP. Repeat against the release package and audit native dependencies before publishing.

## Android runtime comparison

Run `./gradlew --offline -I ../tool/android_inventory.gradle :app:inventoryRuntime` inside android with the reviewed dependencies cached. The task compares the resolved module versions, Flutter plugin projects and artifact hashes against [the runtime inventory](android-runtime.json). Inspect build/android-runtime.json on failure. Do not automatically accept a changed snapshot. The initial debug and release graphs each resolved 94 external modules and 86 artifacts. Some modules describe constraints or select platform variants. These local fingerprints cannot establish publisher authenticity. Native licenses, advisory review, independent provenance and iOS checks are open.

Audio updates switch the active directory only after staging all verses. An interrupted transfer keeps the previous selection. The current app checks downloaded bytes against its compiled policy before playback and can deny previously accepted hashes. Remote signed recall, expiry and physical upgrade tests remain open.

## Mobile release checks

Android invokes the publication check through the Gradle verifyPublication task before the release build. The Runner build script invokes the same check before Flutter compilation for iOS Release. Install Python 3 and OpenSSL on release builders. Verify that the release command fails on an unreviewed checkout. Internal debug builds remain available for evaluation only. Never distribute a debug build.

Distinct public key files alone are insufficient. The verifier also compares public key material exported by OpenSSL. Independent identity checks and protected trust configuration outside the control of the importer are still required. Repository checks alone cannot protect a modified build pipeline. Keep signing credentials separate, protect the release branch, and require the release job before distribution.
