# Quran study sources

Long-press a verse and choose **Deep Tafsir**. **Meaning** uses the existing bundled translations. **Tafsir** and **Verses & Hadith** use remote editions with local storage.

## Data flow

- [Spa5k v1.2.3](https://github.com/spa5k/tafsir_api/tree/v1.2.3) provides the edition catalog and per-ayah text. The model groups supported works by slug. Language names come from catalog metadata. The reader checks the selected work's editions with up to four concurrent requests per selection. Only nonempty responses with matching verse coordinates yield chips. A second selector distinguishes editions in the same language.
- The [Bukhari Tafsir chapter](https://cdn.jsdelivr.net/gh/fawazahmed0/hadith-api@df57907be35291c91ad6a6691180e22ca9920784/editions/eng-bukhari/sections/65.json) is fetched on first use of **Verses & Hadith**. This English index matches explicit numbered citations. Additional links cover [4474](https://sunnah.com/bukhari:4474) and [4704](https://sunnah.com/bukhari:4704) for Al-Fatihah, 4704 for 15:87, and [4964](https://sunnah.com/bukhari:4964) for 108:1. Surah-level references apply to the chapter as a whole.
- Related verses are detected from delimited numeric or Arabic surah-name references in the selected commentary. Detection can miss implicit references and confuse other numbered citations. The source may repeat commentary across several ayahs. A downloaded chapter groups adjacent entries only when their full texts match. The Tafsir view then steps across the group. Meaning and references remain verse-specific.
- jsDelivr, Quran.com and QuranEnc receive the requested resource paths, including edition and verse numbers. Notes, bookmarks and personal settings stay local. The application support directory holds validated responses under `study/` using the SHA-256 of each versioned resource ID as its filename. Offline reading requires both catalog and content to have been saved. A source version change creates a fresh cache namespace.

## Study tools

The three-dot menu opens comparison, book downloads, search, word study and shortcuts to attributed commentaries. The Al-Qurtubi shortcut opens his text without inferring a legal ruling. Missing text stays unavailable. Search covers locally downloaded chapters in the chosen edition. Juz downloads save the whole intersecting chapters. Stop finishes the current chapter and retry skips saved chapters.

- [Quran.com](https://api.quran.com/api/v4/verses/by_key/1:1?words=true&word_fields=text_uthmani&language=en) provides English word meanings and transliteration. The separate grammar list follows the segmentation of [mustafa0x's Quranic Arabic Corpus fork](https://github.com/mustafa0x/quran-morphology/tree/8f38b39016824284f9ed16ae15069ff9102c4acf). Expanding grammar downloads the text file once. Segments are not forcibly aligned with whole words.
- [QuranEnc](https://quranenc.com/en/home/) provides optional annotated translations under Meaning. Muhammad Sadiq and Noor International Center are kept distinct from the bundled text. Review the current edition versions and attribution before release.
- [Sahih Muslim book 56](https://cdn.jsdelivr.net/gh/fawazahmed0/hadith-api@df57907be35291c91ad6a6691180e22ca9920784/editions/eng-muslim/sections/56.json) adds a limited reference index using English Hadith API sequence numbers. These differ from Arabic numbering. The collection names identify the sources. There is no independent grading claim.
- Use the source icon beside a work to copy the verse, edition and revision for reporting a correction. No personal notes are included. To withdraw a reviewed resource, add its previous digest to the withdrawal manifest and publish an updated build. Offline installations cannot receive withdrawals until updated.

## Verification and release

Run `flutter test --no-pub` for local tests and `flutter test --no-pub tool/verify_study_sources.dart` for the opt-in network check. The latter uses a temporary cache and checks both Arabic and English Ibn Kathir for 1:1, the citation of 15:87 and the Bukhari collection.

Unapproved remote commentary and Hadith are limited to debug previews. Profile and release builds require the existing reviewed digest manifest for the catalog, individual entries and Hadith chapter, including cached reads. For Quran.com and QuranEnc the manifest IDs use the prefix study/ followed by the API path after /api/v4/ or /api/v1/ respectively. CDN resource IDs are `study/` followed by the exact CDN path after `/gh/`. Independent content and rights review remain outstanding. Keep the existing publication and audio checks in place.


## Switching and offline copies

**Deep Tafsir** and **Offline downloads → Tafsir** share five primary work names. They remain visible if the catalog cannot load. The reading screen preserves the ayah while changing works. Other languages are listed only for the chosen work. The Arabic IDs for the default entries are shown below.

| Work | Spa5k edition | Publisher metadata |
| --- | --- | --- |
| Ibn Kathir | ar-tafsir-ibn-kathir | [QUL 22](https://qul.tarteel.ai/resources/tafsir/22) |
| Al-Tabari | ar-tafsir-al-tabari | [QUL 37](https://qul.tarteel.ai/resources/tafsir/37) |
| As-Sa'di | ar-tafsir-as-saadi | [QUL 308](https://qul.tarteel.ai/resources/tafsir/308) |
| Al-Jalalayn | ar-tafsir-al-jalalayn | [QUL 523](https://qul.tarteel.ai/resources/tafsir/523) |
| Al-Qurtubi | ar-tafseer-al-qurtubi | [QUL 23](https://qul.tarteel.ai/resources/tafsir/23) |

Each saved chapter displays entry coverage. A chapter with missing entries cannot hide a separately saved ayah. Arabic and English reports from the bundled Bukhari Book 65 are offered separately if the selected commentary is unavailable. The app distinguishes citations of this verse from other citations in the same surah.

On Android, **Import my chapter** accepts a permitted UTF-8 JSON array up to 8 MiB with one entry per available ayah. Each entry has integer `surah` and `ayah` and nonempty `text`. Choose the matching work, language and surah first. The app checks the coordinates and labels the file as a private, unverified copy. Only reviewed provider content may be treated as a publisher download in production.
