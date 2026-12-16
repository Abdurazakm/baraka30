# More and the reading library

## Internal Android edition

The reading library works from the app bundle. The 36 English narrative chapters cover the background of Makkah, the Prophet’s life ﷺ, the early caliphates and transmission of knowledge. The text is an original study guide. It is selective. Neither completeness nor independent authentication has been established. Do not market the text as a verified Seerah edition.

The evidence varies by claim. Quran references open the first verse of the cited passage. Hadith references in the narrative follow the commonly used Sunnah.com numbering. The historical framework draws on Ibn Hisham’s recension of Ibn Ishaq, with later history arranged by Hijri year as in Ibn Kathir’s al-Bidayah wa al-Nihayah. Historical reports need individual evaluation. A reference in a history does not give a report a Sahih grade. Review the references, dates, translations, claims and redistribution permissions before publication.

Selected passages used for comparison include the [first revelation](https://sunnah.com/bukhari:3), [migration](https://sunnah.com/bukhari:3905), [Hudaybiyyah](https://sunnah.com/bukhari/54/19), [Tabuk](https://sunnah.com/bukhari:4418), [Jabir’s pilgrimage narration](https://sunnah.com/muslim:1218a), [the final illness](https://sunnah.com/bukhari/64/472), [collection of the Quran](https://sunnah.com/bukhari:4986) and [Hasan’s reconciliation](https://sunnah.com/bukhari:2704). Compare the [boycott](https://sunnah.com/bukhari:3882) and [early teachers](https://sunnah.com/bukhari:3925) with the related chapters. Check the pilgrimage prompts against [Abu Dawud 1892](https://sunnah.com/abudawud:1892) and Jabir’s account. The prompts repeat at landmarks. There is no claim of a separate fixed dua for each circuit. The calendar signals the [odd nights](https://sunnah.com/bukhari:2017) without identifying an exact Night of Decree.

## Hadith edition and review

The importer in [tool/import_hadith.py](../tool/import_hadith.py) pins the input hashes for four files from [AhmedBaset/hadith-json](https://github.com/AhmedBaset/hadith-json), a transcription derived from Sunnah.com. Rights to the underlying translations have not been independently established. This is an internal review copy. Treat the numbers displayed in this library as local IDs. They are not interchangeable with the narrative citations, other digital providers or printed editions.

| File | Local records | Chapter groups |
| --- | ---: | ---: |
| Bukhari | 7,277 | 97 |
| Muslim | 7,459 | 57 |
| Riyad as-Salihin | 1,896 | 20 |
| Nawawi | 42 | 1 |

The importer preserves source order and normalizes whitespace. The English field combines narrator and text. Some source entries refer back to other reports. Muslim local record 6292 has an original draft translation marked for review. This edition does not supply a grade field. Collection badges describe the work. Other badges show attributions or labels detected in the Arabic wording. None constitute new scholarly grading. Review matches against the text, particularly for composite narrations. Verify revised input hashes and update the output pins in [book_pins.dart](../lib/services/book_pins.dart) before changing an edition. Keep chapter order stable because stored bookmarks and highlights use positions.

## Product decisions

[Quran.com](https://quran.com/it/product-updates/centralized-accounts-across-quran-foundation) groups notes, goals and streaks. [Tarteel](https://support.tarteel.ai/en/articles/12782033-how-do-i-use-the-goals-feature) distinguishes fixed portions from schedules that adjust as progress changes. [Muslim Pro](https://support.muslimpro.com/help/en/articles/quran-new-look-and-feature) brings bookmarks and notes into reading. These patterns informed the replan preview, references in reflections, and saved reading state. Baraka30 uses local preferences. It does not upload journals. The family organizer assigns aliases to page or verse ranges on one shared device. Share sends a human-readable snapshot to the Android chooser. Encrypted progress exchange between installations is available from Family reading. It requires manual sharing.

The original bundled Quran, Hadith and Seerah files always remain installed. Optional working copies can be installed, verified, refreshed and removed without a network connection. Revised core editions arrive with app updates. Tafsir and audio require an initial network download. The repository’s approval gates still apply.

## Recovery and device trials

Encrypted JSON is the default export. Plain JSON includes private journal and charity data. Android document handling has an 8 MiB limit. Store exported files privately. Android protects journal, note, charity, circle, correction, recovery and automatic snapshot values with a device-local Android Keystore key. Preference names, dates in keys and ordinary settings remain visible to the application. Local device authentication can gate access to the journal and its export. Restore accepts a narrowly defined set of records, shows a confirmation, and uses a recovery log. Keep an export of current data before restoring. Legacy version 1 files merge and keep existing notes. Version 2 replaces matching keys and the incoming active plan. The last successful export time belongs to this installation.

Before distribution test Android create/open document cancellation and restore after process death, wrong passwords, device authentication, lock-screen notification privacy, permission denial, reboot, time zone travel, haptics at seven, large text and RTL layouts, chooser cancellation, download interruption and storage exhaustion. Verify all UI translations with native readers. Some screens, source details and study text still use English.
