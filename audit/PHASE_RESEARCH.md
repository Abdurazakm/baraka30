# Baraka30 source review and acceptance criteria

15 December 2026 · Internal development record

The URLs below document research and possible sources. They confer no approval. The later Tasbih update adds referenced Arabic phrases for internal review. No external recordings, credentials, models or dependencies were imported. The application still contains preview content. See [services](services.json), [dataset findings](datasets.json), [review register](register.json) and [remaining work](../IMPLEMENTATION_STATUS.md).

## 0 · Source and release decisions

- [Quran Foundation developer terms](https://api-docs.quran.foundation/legal/developer-terms/) and [Content Sync setup](https://api-docs.quran.foundation/docs/tutorials/content-sync/getting-started/) distinguish eligible synced resources, audio files, fonts and Mushaf images. For each resource, record provider, edition, permitted storage, attribution, update schedule, revocation path and whether application bundling is permitted. Where Content Sync applies, ordinary API responses cannot populate the offline library. Never infer that the existing Quran Android image archive inherits the Foundation's terms.
- A release requires distinct signing identities and item-level review. Service records also require origin, review, rights, reviewer and evidence. Each of the 44 dataset records requires edition, attribution, rights and evidence alongside exact coverage and approval. A dataset inventory change requires deliberate review and updating the test fixture. The checks measure completeness and tampering. People must evaluate the evidence, licensing scope and wording.
- The CI release check is a repository gate. Builds outside that path still need distribution controls. Production signing, recalls, native dependency and app-store reviews remain open.

## 1 · Interface and storage

[Flutter interface guidance](https://docs.flutter.dev/ui/accessibility/ui-design-and-styling) and [W3C resize guidance](https://www.w3.org/WAI/WCAG22/Understanding/resize-text.html) inform large controls, scalable labels and scrolling layouts. Tests cover selected 200% text layouts only. Check actual labels, focus order, localization, contrast and all screens at narrow widths before accessibility sign-off. The [preferences plugin](https://pub.dev/packages/shared_preferences) warns that writes may persist asynchronously. Keep this preview for test data until durable transactional storage, recovery and protected keys are verified.

## 2–3 · Printed pages, meaning and commentary

Compare the [Tanzil metadata](https://tanzil.net/res/text/metadata/quran-data.xml) with the page index and division references. This comparison cannot verify calligraphy or selection placement. Request specialist visual sign-off on the precise archive versions, including decorative opening pages, pause marks and boundaries. Check qualifications and permissions against the actual upstream archive.

The [Ibn Kathir example for 108:2](https://quran.com/al-kawthar/2/tafsirs/en-tafisr-ibn-kathir) and [Tafsir endpoint](https://api-docs.quran.foundation/docs/content_apis_versioned/4.0.0/list-ayah-tafsirs/) are candidate references for grouping. Require author, edition, abridgement, language, passage boundaries and rights before activation. Do not substitute verse translations. The [Amharic QuranEnc edition](https://quranenc.com/en/browse/amharic_sadiq/) has republication conditions including edition/version and corrections. The current package's Amharic text cannot be attributed to that edition without a direct match.

## 4–6 · Azkar, prayer and audio

- [Morning and evening discussion](https://binbaz.org.sa/fatwas/9949/%D9%88%D9%82%D8%AA-%D8%A7%D8%AF%D8%A7%D8%A1-%D8%A7%D8%B0%D9%83%D8%A7%D8%B1-%D8%A7%D9%84%D8%B5%D8%A8%D8%A7%D8%AD-%D9%88%D8%A7%D9%84%D9%85%D8%B3%D8%A7%D8%A1) is a lead for reviewing occasion labels. Verify each report, specific wording, occasion, count and attributed benefit against its own evidence. Personal counters retain no prescribed target. The original list was replaced by a [referenced Tasbih preview](TASBIH_REVIEW.md) awaiting independent review. Automatic daily selections are withheld.
- [Adhan 2.0.0+1](https://pub.dev/packages/adhan/versions/2.0.0%2B1) supplies an algorithm, not local certification. Keep the chosen method and Asr preference visible. Check city dates, daylight changes, local prayer schedules and midnight rollover independently. Six fixed-offset cities cannot provide worldwide travel support. GPS mode still uses the phone zone.
- Authenticate reciter and recording source separately from timing and verse mapping. The empty digest list prevents external recording playback and translation downloads. Test withdrawal, interrupted replacement, offline use and attribution for each future edition.

## 7–8 · Learning and calendars

- [HadeethEnc Amharic](https://hadeethenc.com/am/home) is a candidate for editorial comparison. An available website does not supply the complete editions and distribution evidence required for import. Keep the reviewed count at zero pending graded references, translators and documented reuse rights. The bilingual interface worksheet excludes inline widget text.
- [Hijri 3.0.0](https://pub.dev/packages/hijri/versions/3.0.0) describes a calendar conversion. [Saudi Press Agency's moon-sighting notice](https://www.spa.gov.sa/en/N2270059) illustrates the role of local announcements. Use a visible estimate and a user-controlled shift. Do not alter Gregorian journal dates, prayer calculations or reminder times. The Khatmah planner uses integer division with remainder allocation. Skipped pages remain in their original order, including gaps across rounds.

## 9–10 · Privacy, charity and pilgrimage

[Android backup documentation](https://developer.android.com/identity/data/autobackup) describes differences in manufacturer handling of device transfers. Explicit rules exclude preferences, files and databases from cloud and device transfer. Confirm the installed build on target devices later. Removing the app may erase all local records. No encrypted backup or account recovery is available. Avoid real sensitive entries in this build.

[Nusuk's Umrah service](https://www.nusuk.sa/en/service/umrah-permit/) is a reference for permits. Personal counters do not establish ritual completion. The [ZATCA individual calculator](https://www.zatca.gov.sa/en/eServices/Pages/eservices-306.aspx) is a jurisdiction-specific reference. No financial calculation or payment connection was added. The local charity journal stores decimal amounts as hundredths, with separate SAR and ETB records. Keep calculation methods, valuations, official feeds and specialist review as separate approval requirements.

## 11–12 · Family and practice

[Google Play Families policies](https://support.google.com/googleplay/android-developer/answer/9893335?hl=en) inform the decision to avoid identifiers, recording, account creation and transmission in the household tool. A single shared monthly tally is available. It provides no private child profile or consent workflow. Before adding profiles, verify separation, parental access, storage, deletion and applicable requirements.

[Iqra’Eval](https://aclanthology.org/2025.arabicnlp-sharedtasks.61/) treats pronunciation error detection as an evaluation problem. The local exercise only compares the start of typed text after limited normalization. It cannot evaluate a voice, tajweed or memorization quality. No microphone or speech service is used. Any audio pilot needs opt-in, deletion controls, qualified teachers, representative samples and prespecified criteria for missed and false corrections.
