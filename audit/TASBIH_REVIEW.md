# Tasbih review worksheet

15 December 2026 · Internal preview only

The [generated catalog](../lib/data/fitrahive.g.dart) replaces the hand-written list. The [guided sets](../lib/data/tasbih.dart) retain separate count references. Each imported phrase and set has an independent register entry. A set fingerprint includes the full selected records in order and their pinned origin. [Public release](../tool/phase0.py) requires independent signatures.

## Reproducible open-source import

The source is [Fitrahive Dua & Dhikr at commit 326251f](https://github.com/fitrahive/dua-dhikr/tree/326251f2cf995587304bc55facd8322028d209e4/data/dua-dhikr). Its [MIT notice](fitrahive/LICENSE) is bundled in the app's sources sheet. The [snapshot](fitrahive/) contains five upstream English JSON files, each including Arabic and Latin text. Only the selected fields enter the app. No network call, remote executable, audio file or API key is needed.

Run `python tool/import_dhikr.py --check` for offline verification, or `python tool/import_dhikr.py --fetch --check` to re-fetch the same revision. The importer verifies SHA-256 after LF normalization. To update, review a specific revision and its licensing, compare every source index and identifier against prior selections, refresh the lock after independent inspection and regenerate with `python tool/import_dhikr.py`. Never repurpose an existing personal list identifier for a different reading. Refresh the register and collect new reviews for changed content.

The current import yields 42 entries from 97 records. The [importer](../tool/import_dhikr.py) excludes standalone Quran passages, unresolved references and variants, and records without a numeric reference or a separate citation. It collapses matching normalized Arabic, retaining the first selected record. Shared morning and evening entries can therefore have just one source file. No fixed catalog length is enforced. The source sheet displays one-based record numbers. The register stores zero-based indices. The original upstream notes, suggested repetitions and benefits are excluded. The title for morning record 19 omits the count. Existing counter identifiers are retained where applicable. Incompatible custom lists are left stored until a replacement is saved.

## Count sources

| Session | Source | Counting rule |
|---|---|---|
| After prayer | [Sahih Muslim 597a](https://sunnah.com/muslim:597a) and [Hisn al-Muslim 25](https://hisnmuslim.com/i/ar/25) | Three 33-count phrases followed by one full closing phrase |
| After prayer, alternative | [Sahih Muslim 596](https://sunnah.com/muslim:596) | 33, 33, 34 in a separate set |
| After prayer, forgiveness | [Sahih Muslim 591](https://sunnah.com/muslim:591) | Three requests for forgiveness followed by the supplication in that report |
| Before sleep | [Sahih Muslim 2727a](https://sunnah.com/muslim:2727a) | 34, 33, 33 using this report's order |
| Daily practice | [Sahih Muslim 2691](https://sunnah.com/muslim:2691), [Bukhari 6405](https://sunnah.com/bukhari:6405) and [6403](https://sunnah.com/bukhari:6403) | Two independent daily hundreds. The app presents the shorter one first for practice. No prescribed pairing or order is claimed. |
| Morning and evening | [Sahih Muslim 2692](https://sunnah.com/muslim:2692) | Separate sets with separate counters for the two occasions, each with a target of 100 |
| Morning, three times | [Sahih Muslim 2726a](https://sunnah.com/muslim:2726a) | Repeat the entire phrase three times |

The counter stops at the chosen target. It does not treat a count as a religious minimum, automatically mark worship complete, infer missed obligations or trigger another session. Repeating a completed set requires an explicit restart. Personal practice permits one occurrence of each phrase with a user-chosen count, in selection order. This sets no recommended counts. The open counter has no target. Progress is per set, including its order and counts, and survives closing the screen. It is independent of calendar days and Azkar checkmarks.

## Text checks and limitations

Fitrahive is a secondary source. A file hash establishes correspondence to the recorded snapshot only. Check every candidate against its cited edition for wording, grading, context, Arabic marks, transliteration and rights. The original source and the in-app reference can differ. Three short entries without upstream references use [Muslim 2137a](https://sunnah.com/muslim:2137a). Other cross-references are explicit in the importer's ALIASES map. Two guided readings have documented editorial changes pending independent review.

- The peace supplication omits the additional vocative and its Latin counterpart in line with [Muslim 591](https://sunnah.com/muslim:591).
- The morning threefold phrase adjusts the vowel in the word for creation and the spelling of the following word in line with [Muslim 2726a](https://sunnah.com/muslim:2726a).

The previous 25-entry comparison does not apply to this new import. No blanket authenticity determination has been made.

## Interaction and voice

The [British Museum example](https://islamicworld.britishmuseum.org/collection/RRM53236) informed the cord, contrasting rounded stones and small metal details. [Digital counter research](https://play.google.com/store/apps/details?id=com.webbingstone.tasbeeh) informed feedback and automatic progression. The painter is original Flutter code. Each gesture advances at most one bead. Undo can return to a prior phrase. The gold bead marks the end of the current phrase and the pointer marks the next bead. The colors communicate no sacred meaning.

[Islamic Pro Azkar](https://github.com/YousefAsalya/Islamic-Pro-azkar-API) is a possible dataset for further review. Project licensing alone does not establish rights or speaker attribution for individual recordings. No third-party recordings are bundled. [Android TextToSpeech](https://developer.android.com/reference/android/speech/tts/TextToSpeech) is opt-in per screen. Only an installed Arabic [Voice](https://developer.android.com/reference/android/speech/tts/Voice) that reports no network requirement is requested. Engine quality and behavior depend on the device. The app sends only the selected public phrase to the engine. It does not request microphone access. Synthetic pronunciation can be wrong. Never treat it as reviewed teaching audio.

## Before public release

Obtain independent Arabic, scholarly, transliteration, Amharic UI and rights reviews. Check every transition, pronunciation, interruption and missing-voice state on supported devices. Confirm approved audio licensing, speaker and mapping before replacing the device voice with any recording. See the [automated tests](../test/tasbih_test.dart) for the coverage achievable without hardware.
