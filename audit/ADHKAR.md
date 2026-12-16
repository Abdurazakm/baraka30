# Offline Adhkar library · internal review

The bundled [OpenDua v0.0.5 catalog](https://opendua.hdfund.org/v0.0.5/catalogue.json) follows the [OpenDua methodology](https://opendua.hdfund.org/methodology/). OpenDua is an edition of Hisn al-Muslim by Sa'id ibn Ali ibn Wahf al-Qahtani. Credit Ihsan Labs at the Human Development Fund for the editorial content and structure. [Data rights](https://opendua.hdfund.org/licence/data/) and [audio rights](https://opendua.hdfund.org/licence/audio/) cover the described material under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). OpenDua makes no ownership claim over underlying religious texts. Recitation by Muhammad Jumah for OpenDua. See the [audio notice](adhkar_audio_notice.txt). Amiri Regular and its OFL notice are bundled from [Google Fonts](https://github.com/google/fonts/tree/main/ofl/amiri).

## Arabic typography

The Adhkar reader uses [Noto Naskh Arabic from Google Fonts](https://github.com/google/fonts/tree/ad2e6647e3d97ad5a8b6b5f95042f99161af5915/ofl/notonaskharabic) at weight 500 with Amiri as a second choice. The original variable font is bundled unchanged under the filename NotoNaskhArabic.ttf and works offline. Copyright 2022 The Noto Project Authors. The [SIL Open Font License 1.1](../assets/fonts/NotoNaskhArabic-OFL.txt) is available in Sources & credits. SHA-256 of the font is `67b5a525a661b607971fbd3f96a81b89d3a768e74534fca84f18ac97e6fab72f`.

The font applies to the presentation only. Check Arabic shaping, stacked marks and line breaks with both fonts at normal and enlarged sizes during device and independent content review.

## Edition and presentation

132 chapters contain 267 numbered entries. This edition includes 37 instruction or narration entries without recitations. Preserve them as readings. When the edition gives no other reference, cite its Hisn entry number. Do not infer a hadith number or grade. The reader separates variants and speakers and keeps their source order. A recording belongs to its whole step and is available on its first item. Recitation counts follow explicit item times. A single completion tap otherwise tracks one reading. The nested repeated sequence is presented round by round.

Short English labels, keywords and illustration compositions are Baraka30 additions. Chapter 27 remains intact. Morning and evening shortcuts select the matching variants, leaving out 97 for morning and 94–95 for evening. These are navigation choices for review. The milk shortcut selects the milk variant of 179. Four supplementary readings from [Fitrahive](fitrahive/selected-dua.json) use zero-based indices 1, 2, 4 and 5 under the [MIT notice](fitrahive/LICENSE). The fifth entry is a general supplication about good character from [Daily dua](fitrahive/daily-dua.json), index 34. They are separate from the 267. No dedicated formula for looking in a mirror or for suhoor was introduced. Search for suhoor leads to general eating guidance. English is the available translation. Arabic is the source text.

### Bedtime and feelings

See the [comfort and bedtime review notes](ADHKAR_COMFORT.md) for the 27 feeling choices, original edition identifiers, optional bedtime checklist, media controls, card sharing and language review.

The Before sleep shortcut opens chapter 28, entries 99–111, including the instruction at 110. It reuses the reader’s saved position and does not add a separate completion requirement or change the morning and evening totals.

The [feeling labels and reading links](../lib/features/adhkar/feelings.dart) are Baraka30 navigation choices. The [Hisn al-Muslim chapter index](https://sunnah.com/hisn) and bundled edition provide the contexts. Suggestions open existing entries and preserve their wording, conditions, variants and sources. The labels carry no new religious prescriptions or promises of a particular effect. Review the editorial associations independently before publication.

The picker does not save a mood history. Existing counts, bookmarks and reading positions still work in the reader. The [navigation tests](../test/adhkar_feelings_test.dart) cover every mapping, selection privacy, bedtime resume, search, filtering and enlarged text.

## Integrity and review

### Reading and practice

Open a reading to use focus mode, Arabic only, pinch to resize and the text settings. The reading background affects the Adhkar reader only. Non-recitation instructions remain visible. The pinned counter applies to the selected part of a multi-part entry. Tap the part selector to switch. Narrations without a recitation have no counter. Memory practice masks the end of a passage. Reveal words individually or show the complete text. Copy and share always use the original entry.

Morning and evening cards show outstanding repetitions converted to an approximate reading time at 90 Arabic words per minute, rounded up to the next minute. This is an interface estimate. The app sets no religious reading speed. Morning and evening completion is local to the calendar day. Android uses dated reminders for the following 30 days if a completed session has a reminder still due today. Opening the app refreshes the schedule. Undoing completion restores the regular schedule unless a personal routine has already marked the session complete. Device scheduling and permission tests remain pending.

The entry menu opens folders, source details and an issue report. Folders use local storage separate from the bookmark archive. Issue reports include the source, entry ID, view and the user's explanation. Users can copy them or open the system share sheet. No review inbox is connected. The catalog has no separate grading records. The app preserves the published references and indicates pending review.

### Recitation review

The bundled catalog lists Muhammad Jumah. OpenDua provides [audio licensing details](https://opendua.hdfund.org/licence/audio/) for his recordings. A recording can cover more than one item. Highlight the active recording step as a unit. Listen and repeat pauses after a whole recording, using the recording duration and playback rate, with a continue button. No audio event completes a count.

No approved additional recordings or Adhkar word intervals are included. The optional [recording guide loader](../lib/features/adhkar/recording_guide.dart) requires separate approved digests for the guide index and each matching recording. The index path is `assets/data/adhkar_guides.json`. It maps the exact step ID to a list of recording objects. Each object contains `asset`, `reciter`, `credit`, `durationMs`, `texts` and `cues`. The ordered Arabic strings must match the catalog exactly. Each cue contains a start in milliseconds, an exclusive end, a zero-based part index and a zero-based whitespace-delimited word index. Gaps stay unhighlighted. An empty list gives audio only. A second voice needs its own reviewed credit, recording rights, file in the format `assets/data/adhkar-guide-NAME.mp3` and independent listening review. Existing audio hashes are integrity evidence only. No approval follows from a checksum or a passing test.

To reproduce, put the pinned catalog in assets/data/hisn_al_muslim.json and the [audio release](https://audio.opendua.org/hisn/v0.0.3/opendua-audio-hisn-v0.0.3.zip) in build/opendua.zip. Run `python tool/adhkar.py --build` then `python tool/adhkar.py`. The verifier compares the catalog digest, regenerated topic metadata, illustration path manifest, recording names and all recording hashes. The Phase 0 register includes each entry with its audio hashes plus the supplementary records. Recheck citations, variants, repetitions, timing, wording, licensing, font rendering, pronunciation, and every audio mapping independently before publication. No independent approval is claimed. User-selected sharing does not happen automatically.

[Optional PNG paths](../assets/images/adhkar/manifest.txt) correspond to the 138 navigation cards. Use wide artwork around 2:1 and keep the main subject centered. Vector compositions render when no override exists. Rebuild after adding assets.
