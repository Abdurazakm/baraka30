# Quran study sources

Long-press a verse and choose **Deep Tafsir**, or tap a verse in Study and choose **Tafsir**. Both routes use the same reader. The numbered heading opens the section list. The scholar bar and section controls stay visible over long text. The book icon lists additional works. Bookmark or highlight a section to reopen it from **Saved & notes**. These marks belong to the ayah and section, across all editions. Reading backups include them.

## What each section contains

| Section | Sources and scope |
| --- | --- |
| Core meaning & context | The current Quran translation, optional QuranEnc notes and a separate concise explanation from Al-Mukhtasar where available. |
| Asbab al-Nuzul | Al-Wahidi’s entry may cover a larger passage. Its inclusion does not certify each report. |
| Primary Tafsir | The complete returned entry. Long lines are paced at sentence, clause or word boundaries. Numbered dividers are reading aids. English Ibn Kathir is an abridged edition. |
| Scholars & commentary | A reading question, source paragraphs containing indexed scholarly terms, bundled word glosses, a link to roots and grammar, and a separately attributed comparative reading. Term matches do not establish a ruling or scholarly consensus. |
| Hadith & reports | The Hadith API supplies Sahih al-Bukhari and Sahih Muslim in English with Arabic where available. The index covers selected reports and uses the provider’s numbering. |
| Related Quran verses | References detected in the selected commentary and reports from the Hadith API. Tap a verse to study it, then use Back to return. |
| Lessons & practice | Baraka reflection questions and, when available, the Arabic Tadabbur wa ‘Amal entry. The latter covers a Quran page. Check the quoted ayah for each exercise. |

## Data flow

- [Spa5k v1.2.3](https://github.com/spa5k/tafsir_api/tree/v1.2.3) provides the edition catalog and per-ayah text. The model groups supported works by slug. Language names come from catalog metadata. The reader checks the selected work's editions with up to four concurrent requests per selection. Only nonempty responses with matching verse coordinates yield chips. A second selector distinguishes editions in the same language.
- The [Bukhari Tafsir chapter](https://cdn.jsdelivr.net/gh/fawazahmed0/hadith-api@df57907be35291c91ad6a6691180e22ca9920784/editions/eng-bukhari/sections/65.json) is fetched when opening **Hadith & reports** or **Related Quran verses**. The English index matches explicit numbered citations. Arabic rows are joined only when the book, position, sequence and Arabic reference agree. Bukhari API rows 4569, 4669 and 4913 have damaged Arabic in this revision and are shown in English only. Additional links cover [4474](https://sunnah.com/bukhari:4474) and [4704](https://sunnah.com/bukhari:4704) for Al-Fatihah, 4704 for 15:87, and [4964](https://sunnah.com/bukhari:4964) for 108:1. Surah-level references apply to the chapter as a whole.
- Related verses are detected from delimited numeric or Arabic surah-name references in the selected commentary. Detection can miss implicit references and confuse other numbered citations. The source may repeat commentary across several ayahs. A downloaded chapter groups adjacent entries only when their full texts match. The Tafsir view then steps across the group. Meaning and references remain verse-specific.
- jsDelivr, GitHub, Quran.com and QuranEnc receive the requested resource paths, including edition and verse numbers. Notes, bookmarks and personal settings stay local. The application support directory holds validated responses under `study/` using the SHA-256 of each versioned resource ID as its filename. Cached core chapters remain readable when the catalog is unavailable. Other editions need a saved catalog. A source version change creates a fresh cache namespace.

## Study tools

The three-dot menu opens comparison, book downloads, search, word study and shortcuts to attributed commentaries. The Al-Qurtubi shortcut opens his text without inferring a legal ruling. Missing text stays unavailable. Search covers locally downloaded chapters in the chosen edition. Juz downloads save the whole intersecting chapters. Stop finishes the current chapter and retry skips saved chapters.

- [Quran.com](https://api.quran.com/api/v4/verses/by_key/1:1?words=true&word_fields=text_uthmani&language=en) provides English word meanings and transliteration. The separate grammar list follows the segmentation of [mustafa0x's Quranic Arabic Corpus fork](https://github.com/mustafa0x/quran-morphology/tree/8f38b39016824284f9ed16ae15069ff9102c4acf). Expanding grammar downloads the text file once. Segments are not forcibly aligned with whole words.
- [QuranEnc](https://quranenc.com/en/home/) provides optional annotated translations under Meaning. Muhammad Sadiq and Noor International Center are kept distinct from the bundled text. Review the current edition versions and attribution before release.
- [Sahih Muslim book 56](https://cdn.jsdelivr.net/gh/fawazahmed0/hadith-api@df57907be35291c91ad6a6691180e22ca9920784/editions/eng-muslim/sections/56.json) adds a limited reference index using English Hadith API sequence numbers. These differ from Arabic numbering. The collection names identify the sources. There is no independent grading claim.
- **About this Tafsir**, the source icon, shows the author, original title, language, provider, version, license, review and storage status. [about.dart](about.dart) holds the facts for the five main works. For other works it says that the provider does not state the author clearly. Notices on the reading screen stay where they are. To withdraw a reviewed resource, add its previous digest to the withdrawal manifest and publish an updated build. Offline installations cannot receive withdrawals until updated.

## Verification and release

Use `flutter test --no-pub tool/verify_tafsir_switching.dart` for a live check of the five Arabic works, three companion editions, and bilingual report matching with an offline replay. Run `flutter test --no-pub` for local tests and `flutter test --no-pub tool/verify_study_sources.dart` for the opt-in network check. The latter uses a temporary cache and checks both Arabic and English Ibn Kathir for 1:1, the citation of 15:87 and the Bukhari collection.

Unapproved remote commentary and Hadith are available as previews in debug and internal QA builds. Production profile and release builds require the existing reviewed digest manifest for the catalog, individual entries and Hadith chapter, including cached reads. For Quran.com and QuranEnc the manifest IDs use the prefix study/ followed by the API path after /api/v4/ or /api/v1/ respectively. For Tafsir the resource ID retains the version tag `v1.2.3` in place of the commit hash. Independent content and rights review remain outstanding. Keep the existing publication and audio checks in place.


## Switching and offline copies

**Deep Tafsir** and **Offline downloads → Tafsir** share five primary work names. They remain visible if the catalog cannot load. The reading screen preserves the ayah while changing works. Other languages are listed only for the chosen work. The Arabic IDs for the default entries are shown below.

| Work | Spa5k edition | Publisher metadata |
| --- | --- | --- |
| Ibn Kathir | ar-tafsir-ibn-kathir | [QUL 22](https://qul.tarteel.ai/resources/tafsir/22) |
| Al-Tabari | ar-tafsir-al-tabari | [QUL 37](https://qul.tarteel.ai/resources/tafsir/37) |
| As-Sa'di | ar-tafsir-as-saadi | [QUL 308](https://qul.tarteel.ai/resources/tafsir/308) |
| Al-Jalalayn | ar-tafsir-al-jalalayn | [QUL 523](https://qul.tarteel.ai/resources/tafsir/523) |
| Al-Qurtubi | ar-tafseer-al-qurtubi | [QUL 23](https://qul.tarteel.ai/resources/tafsir/23) |

Each saved chapter displays entry coverage. A chapter with missing entries cannot hide a separately saved ayah.

## Source verification

Both jsDelivr and the GitHub fallback use [one fixed revision](https://github.com/spa5k/tafsir_api/tree/b6d01854b1b2e019e66cdaef6132e25521ee86f2/tafsir). The app checks the catalog SHA-256 before reading edition metadata, rejects redirects and validates the requested surah and ayah before saving text. A missing verse stays unavailable. The fallback handles network and service errors. Content review is a separate production requirement.

The downloads screen manages provider chapters only. Earlier imports remain untouched and the reader ignores them. The app provides no file picker or export action for Tafsir.
