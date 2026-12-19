# New features

Use this file for capabilities we want to add to Baraka. Record changes to existing behavior in [Fixes to existing features](CURRENT_FEATURE_FIXES.md).

## Implementation status

Updated 2026-12-19 on branch `feature/new-features`. See [Islamic Library and Daily Baraka Streak](ISLAMIC_LIBRARY_AND_STREAK.md) for how each part works and the [runbook](TESTING_AND_RELEASE_RUNBOOK.md#verification-record) for test results.

| ID | Built in the app | Still open |
| --- | --- | --- |
| NEW-01 | No translation was added. 21 candidate editions are listed in the [source register](../audit/library_sources.json). | Choose languages and editions. Get written permission for offline copies. Review each text. |
| NEW-02 | **About this Tafsir** opens from the reader's information button. All notices on the reading screen stay. | Agree which notices must stay under FIX-06. |
| FEATURE-03 | Five sections, all topics and the eight questions, search, lessons, quizzes, downloads and reminders. | Permission and review for every lesson. |
| FEATURE-04 | Collections, search, reader, downloads, narration and reminders. | Permission and review for every biography, and reviewed names of the Companions. |
| FEATURE-05 | All 25 prophets, reader, Quran passages, timeline, family tree and map. | Permission and review for every account and historical record. |
| FEATURE-06 | Separate library for complete works. The current Seerah files are unchanged. | Permission and review for every book. |
| FEATURE-07 | Activities, calendar, freezes, badges, reminders and backup. | Language review, and reminder checks on physical phones. |

The new interface wording in Amharic, Arabic, Oromo, Tigrinya and Somali is a draft until fluent reviewers approve it.

## Proposals for discussion

| ID | Proposed feature | Decision needed |
| --- | --- | --- |
| NEW-01 | Additional Quran translations for offline reading | Which languages and editions should we prioritize? For each candidate, verify the translator, publisher, source, redistribution permissions and independent review status before deciding whether to offer it. See FIX-05 for the existing download list. |
| NEW-02 | About this Tafsir | Should an information button on the reader open a sheet with the author, original work, language, provider, attribution, license and review status? Agree on which information must also remain on the reading screen under FIX-06. |

## Agreed features

### FEATURE-03 — Islamic Essentials · መሠረታዊ የኢስላም እውቀት

**Agreed on 2026-12-18. Status — In progress, publication blocked.** The app side is built and tested. Nothing is published, because no edition has recorded permission or a completed review. Provider access, redistribution rights and scholarly review remain open for each edition.

**User need** — Give new Muslims, young learners and experienced readers a free place to learn the foundations of Islam, follow a practical worship guide or look up a question in their own language. Organize existing educational material for comfortable reading. Keep the author's meaning, evidence and qualifications intact.

#### How readers find a lesson

| Section | What the reader can do |
| --- | --- |
| Start Learning | Choose a guided path or open any topic directly. No lesson requires completing another first. |
| Worship Guide | Follow numbered steps for practices such as Wudu and Salah, with illustrations and audio where available. |
| Daily Muslim Life | Browse everyday manners, family life, spiritual development and seasonal guidance. |
| What Should I Do? | Search a situation in everyday language and open a sourced answer with supporting evidence. |
| My Learning | Resume a lesson, revisit bookmarks, manage downloads and see progress and completed lessons. |

Offer three levels across these sections. **Essential knowledge** covers foundational beliefs and personal obligations (*Fard Ayn*). **Practical knowledge** covers common situations, mistakes and exceptions. **Further learning** covers detailed explanations and recognized scholarly differences.

**First release** — Prioritize foundational beliefs, purification, prayer, Ramadan and fasting, and practical questions related to these topics. Expand the remaining subjects as reviewed material becomes available in each language. The full curriculum below remains in scope.

#### Curriculum

1. **Essential Islamic knowledge**
   - **Aqeedah** — Tawheed, Shirk, the six pillars of Iman, Qadar and Nifaq.
   - **Understanding Islam** — Shahadah, the five pillars, Islam, Iman and Ihsan.
   - **Taharah** — Purification, Najasah, conditions and steps of Wudu, what invalidates Wudu, Ghusl, Tayammum and practical examples.
   - **Salah** — Conditions (*Shurut as-Salah*), pillars (*Arkan*), obligations (*Wajibat*), Sunnah, how to pray, invalidators and common mistakes.
   - **Fasting** — Ramadan, voluntary fasting, conditions, intentions, invalidators, exemptions, missed fasts, Qada and Kaffarah.
   - **Zakat** — Conditions, Nisab, calculation, eligible recipients and Zakat al-Fitr.
   - **Hajj and Umrah** — Requirements, preparation, step-by-step rituals, restrictions and common mistakes.
2. **Special situations in worship** — Sujud as-Sahw, joining congregational prayer late, combining and shortening prayers while travelling, praying during illness or physical limitations, making up missed prayers, wiping over socks, purification without water and doubts during Wudu or Salah. Include Jumu'ah, Eid, Witr, Duha, Tahajjud, Istikhara and Janazah prayers.
3. **Everyday Muslim life** — Eating and drinking, sleeping and waking, entering and leaving home, mosque etiquette, visiting the sick, sneezing and yawning, clothing, personal hygiene, neighbours' rights, hospitality, friendship, travel and greetings.
4. **Halal and Haram** — Food and drink, Riba, financial transactions, business, employment, earnings, loans, debts, bribery, dishonesty, gambling, backbiting, slander, social media etiquette, promises, oaths, vows, major sins and repentance.
5. **Family and relationships** — Parents' rights, marriage, spouses' responsibilities, raising children, family ties, divorce, reconciliation, inheritance fundamentals and orphans' rights. Include women's purification, menstruation, postpartum bleeding and related prayer and fasting guidance.
6. **Spiritual development** — Sincerity (*Ikhlas*), consciousness of Allah (*Taqwa*), reliance on Allah (*Tawakkul*), patience (*Sabr*), gratitude (*Shukr*), repentance and its conditions (*Tawbah*), attentiveness in prayer (*Khushu*), showing off (*Riyaa*), anger, envy, arrogance, pride, strengthening Iman and the conditions and etiquette of Du'a.
7. **Islamic calendar and special occasions** — Friday practices, Ramadan preparation, Laylat al-Qadr, six days of Shawwal, the first ten days of Dhul Hijjah, Arafah, Ashura, the white days (*Ayyam al-Bid*), monthly voluntary fasting, Eid al-Fitr, Eid al-Adha and Udhiyah.
8. **Death and the Hereafter** — Preparing for death, Islamic wills, responsibilities after a death, washing and shrouding the deceased, funeral prayer, burial, grave visitation, Barzakh, resurrection, accountability, Jannah and Jahannam.
9. **Understanding the Quran and Sunnah** — Quran reading etiquette, introductory Tajweed, meanings of common prayer recitations, Al-Fatihah, short Surahs and their meanings, Hadith classifications, scholarly differences and the four Madhhabs.
10. **Practical questions and answers** — Link each situation below to a reviewed answer, its supporting Quran or Hadith references, source attribution, relevant circumstances and recognized differences of opinion where applicable.

#### Initial questions for “What Should I Do?”

- I forgot how many Rak'ahs I prayed. What should I do?
- I overslept and missed Fajr. What should I do when I wake up?
- I accidentally ate while fasting. What should I do next?
- I joined the Imam during Ruku. How do I count that Rak'ah?
- I cannot find water for Wudu. How can I prepare for prayer?
- I am travelling during Ramadan. What are my options for fasting?
- I am unsure whether my Wudu is still valid. What should I do?
- I want to repent for a past sin. Where do I begin?

#### Content providers and sample material

Use this list to locate existing lessons. Coverage varies by topic and language. These links identify candidates for evaluation. They do not establish permission to copy, adapt, translate or distribute a lesson offline.

| Provider | Intended use | Next check |
| --- | --- | --- |
| [Learning Islam – Taa Platform](https://learningislam.com/am) | First choice for structured lessons and assessments. Amharic examples appear below. | Check the [official integration documentation](https://learningislam.com/en/api-documentation), account requirements, available languages and permitted uses of lesson text, quizzes and media. |
| [IslamHouse](https://islamhouse.com/en/services) | Supplementary books, reference material, articles and recordings. | Identify the author, publisher and rights notice for each work and translation. Check whether excerpts and offline copies are permitted. |
| [IslamEnc – What Muslim Children Must Know](https://kids.islamenc.com/am) | Short questions and answers for beginners. The [Amharic Fiqh section](https://kids.islamenc.com/am/browse/category/20) includes practical purification questions. | Check age suitability, attribution and reuse terms for each language edition. |
| [IslamContent](https://islamcontent.com/en) | Find additional multilingual lessons and media when a topic or language is missing. | Trace each item to the original publisher, check its terms and avoid duplicate editions shared with other catalogs. |

**Amharic starting points from Learning Islam**

- [Shahadah — ሁለቱ የምስክርነት ቃል](https://learningislam.com/am/topic/13/lessons)
- [Purification and Wudu — ንጽህና](https://learningislam.com/am/topic/1/lessons)
- [Salah, including its conditions and steps — ሶላት](https://learningislam.com/am/topic/7/lessons)
- [Pillars, obligations and invalidators of Salah](https://learningislam.com/am/lesson/26)
- [Ramadan and fasting — ጾም](https://learningislam.com/am/topic/9/lessons)

#### Implementation method

1. **Build a source register.** Map every topic and question to candidate material by language. Record a stable lesson ID, provider, source URL, author, publisher, translator, edition, date, references and any stated school of thought. Track permissions for display, restructuring, translation, audio, images, quizzes and offline distribution separately. Record evidence, reviewer and review date. Leave gaps visible in the planning register.
2. **Check the lesson before release.** Have a qualified reviewer check the religious content, evidence and context. Ask fluent speakers to check terminology and readability under FIX-10. Identify school-specific rulings and distinguish shared teachings from documented scholarly differences. Keep source qualifications beside the relevant guidance. Where reuse remains unclear, offer a clearly labelled link to a reviewed original if permitted. Never present an external link as a saved lesson.
3. **Prepare a lesson catalog.** Use provider-approved feeds or licensed exports. Keep access credentials outside the APK. Organize approved material under stable topic, lesson and edition IDs. Store headings, ordered steps, explanations, practical examples, common mistakes, questions, references, optional media and assessments. Connect multiple entry points to the same lesson so progress follows the reader.
4. **Build the reader.** Add Islamic Essentials to the learning area. Use short sections, expandable details, numbered steps, adjustable text size, dark mode, right-to-left layout and contextual language selection. Include an accessible **About this lesson** link for attribution and review details. Link cited verses and Hadith to the appropriate Baraka reader where available. Offer optional audio, illustrations and self-check quizzes only for approved material.
5. **Support discovery and revision.** Extend `lib/screens/library_search.dart` with localized titles, synonyms and common questions. Return reviewed answers and related lessons. If no answer matches, offer related topics without inventing a ruling. Assess reuse of the reference and quiz components in `lib/screens/learning_tools.dart`. Save bookmarks, reading position, completion and quiz progress locally, separately from removable content.
6. **Keep downloads optional.** Ship a small catalog and load approved lessons on demand. Reuse the integrity checks, progress, pause and resume behavior of `lib/services/content_store.dart` and the Offline downloads screen. Support individual lessons, topic packs and separate media downloads. Show sizes before bulk downloads. Follow FIX-01 and FIX-02 for missing content. Keep verified saved lessons readable offline. Verify updates before replacing files and respect withdrawals.
7. **Offer optional daily learning reminders.** Let readers enable or disable reminders and choose a time. Follow FIX-08 so tapping a reminder opens the relevant lesson, including after a cold start. Prefer a saved lesson when offline.

#### Acceptance checks

- Reach the same lesson through the guided path, a practical question and search. Verify that bookmarks, progress and the resume position agree across all three.
- Check each curriculum area and all eight initial questions against the source register. Publish only the reviewed material available for the selected language. Show genuine gaps without substituting a different language silently.
- Verify that a reader can distinguish a viewable external source from an offline lesson. Confirm that attribution, evidence, review status and qualifications remain accessible after downloading.
- Test an offline first visit, an interrupted download, retry, a corrupted update and removal of a lesson pack. Confirm saved progress and bookmarks survive removal and reinstallation of the pack.
- Check readable Amharic and Arabic layouts, large text, dark mode, optional audio, illustrations, quizzes, reminder opt-out and the destination of a reminder tap.
- Verify Android 8 compatibility and the initial size target below 20,000,000 bytes for each processor-specific compact APK.

### FEATURE-04 — Stories of the Sahaba · የሶሐቦች ታሪክ

**Agreed on 2026-12-18. Status — In progress, publication blocked.** The app side is built and tested. Nothing is published, because no edition has recorded permission or a completed review. The books below are candidates. Scholarly review and permission to embed, format and distribute each edition remain pending.

**User need** — Read the lives of the Companions of Prophet Muhammad ﷺ in a comfortable, distraction-free Baraka reader. Baraka provides navigation, typography and reading tools. The original authors and translators supply the entire narrative.

#### Reading choices

| Format | How it appears in Baraka |
| --- | --- |
| **Detailed biography** | Primary choice. Open the authorized, in-depth biography at its first chapter or the reader's saved position. Prefer a chronological account covering the Companion's life as fully as the historical record allows. |
| **Short biography** | Optional secondary choice. Show it only when a separately published, reviewed and authorized shorter account exists in the selected language. Identify its own author, edition and reading time. |
| **Selected stories** | Label collections of individual incidents accurately. Keep them distinct from biographies that span a lifetime. |

When only a short biography or selected stories are available, show the actual format and explain that a detailed edition is unavailable in that language. Never invent missing events, generate an abridgment, combine authors into a single account or silently substitute a different language. **Continue reading** always resumes the exact edition the reader chose.

#### Evaluating a detailed biography

Use this checklist to compare candidate books. Retain each author's chapter order and headings. Some events or periods will not apply to every Companion.

| Period | Coverage to look for |
| --- | --- |
| Early life | Birth, lineage, family background, childhood and life before Islam. |
| Embracing Islam | Acceptance of Islam, relationship with the Prophet ﷺ, persecution, hardships and sacrifices. |
| Major events | Migration, significant historical events, battles and missions where documented. |
| Personal life and contributions | Character, family life, scholarship, teaching and contributions to the community. |
| Later years | Life after the Prophet's passing where applicable, leadership, achievements, final days, death and legacy. |
| Evidence | Original references, footnotes, qualifications and distinctions between historical accounts. |

#### Candidate books and content providers

| Provider or catalog | Work | Intended use |
| --- | --- | --- |
| [International Islamic Publishing House](https://iiph.com/product/abu-bakr-as-siddeeq-his-life-and-times-2/) | *Abu Bakr as-Siddeeq: His Life and Times* by Dr. Ali Muhammad As-Sallabi | First candidate for the detailed reader. Review its chronology, sources and coverage before selection. |
| [Darussalam Publications](https://darussalam.com/sayedina-abu-bakr-siddique-r-2vol-set/) | *Sayedina Abu Bakr Siddique*, two-volume set by Ali Muhammad Sallabi | Compare the edition, translator and rights with the IIPH edition. Check for duplicate material. |
| [IslamHouse](https://islamhouse.com/en/books/2773250) | [*Abu Bakr As-Siddiq*](https://d1.islamhouse.com/data/en/ih_books/single2/en_Abu_Bakr_As_Seddeeq.pdf) by Osama Emara, translated by Manal Qutub | Candidate for an optional 25-page account covering his background through his final moments. |
| [Darussalam catalog](https://darussalam.com/stories-from-the-lives-of-the-sahaba-vol-1/) | *Stories From the Lives of the Sahaba*, vol. 1, by Dr. Abdur Rahman Rafat Pasha | Selected accounts. Confirm rights with the publisher or rights holder of the specific translation. |
| [Darussalam catalog](https://darussalam.com/great-women-of-islam-who-were-given-the-good-news-of-paradise/) | *Great Women of Islam* by Mahmood Ahmad Ghadanfar | Biographies of the Mothers of the Believers and other female Companions. Assess each chapter's depth individually. |
| [Darussalam catalog](https://darussalam.com/golden-stories-of-Ali-bin-abi-Talib/) | *Golden Stories of Ali Bin Abi Talib* | Selected events from the life of Ali ibn Abi Talib. |

**Proposed first comparison** — Evaluate the detailed and short Abu Bakr editions side by side. A catalog listing, free PDF or purchased book alone does not establish permission to embed or redistribute it. Verify each language edition independently, including Amharic. Keep unapproved works out of the in-app reader.

#### Library and reader design

- Give Stories of the Sahaba its own library with links from Seerah and Islamic Essentials. Lead with **Continue reading**, then search by name, browse all Companions or choose a collection.
- Offer collections for the Rightly Guided Caliphs, the Ten Promised Paradise, Mothers of the Believers, female Companions, young Companions, scholars, Companions from different nations, the Ansar and the Muhajirun. A single biography may appear in several collections without duplicating its text or progress.
- Display the Companion's name in Arabic and the reader's language where verified. Show the work, author, format, estimated reading time and progress. Keep edition details available through **About this book**.
- Use readable typography, generous margins, adjustable text size and line spacing, light, parchment, sepia and dark themes, full-screen reading and smooth chapter navigation. Use restrained geometric decoration, calligraphy or authorized landscape and architectural artwork. Avoid depictions of the Prophet ﷺ and his Companions.
- Support a chapter list, previous and next chapter, next biography, bookmarks, private highlights, optional daily reading reminders and authorized audio narration. Keep personal annotations separate from the published text.

#### Implementation method

1. **Verify the source and edition.** Extend the FEATURE-03 source register with the Companion, book, volume, edition, translator, language, publisher, rights holder, source link and evidence of permission for in-app display, formatting, chapter distribution, offline storage, artwork and audio. Record scholarly review of the source, narrations and translation. Exclude unverified accounts from publication.
2. **Preserve the original work.** Obtain an authorized digital edition from the provider. Import the complete text, chapter order, paragraphs, citations and footnotes. Compare the rendered edition against the approved original before release. Preserve any uncertainty the author reports. Add no dialogue, summaries, historical claims, interpretations or lessons. Keep Baraka branding outside the narrative.
3. **Build the catalog.** Assign stable identifiers to Companions, works, editions, volumes, chapters and passages. Index verified name variants and collection membership. Link each reading option to its own edition. Default to the detailed edition on first open and preserve the reader's explicit choice thereafter.
4. **Build the reader and save progress.** Extend library search and reuse the app's reading preferences where suitable. Save the last chapter and passage, progress, bookmarks and highlights locally per edition. Anchor positions to passages so font changes and screen rotation retain the reader's place. Support right-to-left text and contextual interface wording under FIX-10.
5. **Deliver content on demand.** Keep books and audio outside the initial APK. Offer individual biographies, authorized stories or entire collections for download with sizes shown up front. Reuse the verified download and offline flows in `lib/services/content_store.dart` and FIX-01/02. Support pause, resume, retry and removal. Verify files before replacing an edition. Preserve reading progress when downloads are removed.
6. **Connect optional reminders.** Follow FIX-08 so a reminder opens the chosen biography and saved passage. If the edition is missing offline, retain the destination and offer the download prompt.

#### Acceptance checks

- Test detailed-only, short-only, both formats, selected stories only and no approved edition in the selected language. Verify that labels match the sources and the detailed biography is primary wherever available.
- Compare the full text and references with each approved edition. Verify that the source, author, translator, publisher and edition are accessible offline. Confirm that unapproved content cannot be opened or downloaded.
- Switch between formats, languages, collections and volumes. Confirm that each edition retains its own reading position and annotations, including after restart, text resizing and offline use.
- Test search, chapter navigation, themes, large text, Arabic and Amharic layouts, reminder taps and optional audio. Check interrupted downloads, damaged files, retry and removal on Android 8 and a recent Android version. Retain the shared compact APK size target.

### FEATURE-05 — Stories of the Prophets · የነብያት ታሪክ · قصص الأنبياء

**Agreed on 2026-12-18. Status — In progress, publication blocked.** The app side is built and tested. Nothing is published, because no edition has recorded permission or a completed review. Candidate editions still need coverage checks, scholarly review and permission for in-app use and offline distribution.

**User need** — Read detailed, trustworthy accounts of the prophets from Adam (AS) to Muhammad ﷺ in Baraka. Readers can choose a shorter published account or explore Quran references without losing their place in the book.

#### Reading choices

| Choice | Reader experience |
| --- | --- |
| **Detailed biography — primary** | Open the full approved account by default on first visit. Keep the author's chapter sequence, wording, evidence and qualifications. Resume the chosen edition on return. |
| **Short biography — optional** | Offer a separately published, authorized and reviewed shorter account when one exists in the selected language. Display its author, edition and reading time. Keep its progress separate. |
| **Direct Quran integration — optional** | Let readers follow a cited verse or browse related passages. Offer the Arabic text, available translations, recitation and Tafsir. Return to the exact passage in the biography. Readers can finish the book without opening the Quran tools. |

If a detailed edition is unavailable, identify the available format and language clearly. Never present a short account as a complete biography. If little is documented about a prophet, preserve the limits of the evidence. Retain the book's original citations even when interactive Quran links are hidden.

#### Collection of 25 prophets

Cover the 25 prophets named in the Quran. The following order is for browsing. Some historical sequences are uncertain. [Quran 40:78](https://quran.com/ghafir/78) also mentions messengers whose stories were not related.

| Order | Name | Arabic |
| --- | --- | --- |
| 1 | Adam | آدم |
| 2 | Idris | إدريس |
| 3 | Nuh | نوح |
| 4 | Hud | هود |
| 5 | Salih | صالح |
| 6 | Ibrahim | إبراهيم |
| 7 | Lut | لوط |
| 8 | Ismail | إسماعيل |
| 9 | Ishaq | إسحاق |
| 10 | Yaqub | يعقوب |
| 11 | Yusuf | يوسف |
| 12 | Ayyub | أيوب |
| 13 | Shuayb | شعيب |
| 14 | Musa | موسى |
| 15 | Harun | هارون |
| 16 | Dhul-Kifl | ذو الكفل |
| 17 | Dawud | داود |
| 18 | Sulayman | سليمان |
| 19 | Ilyas | إلياس |
| 20 | Al-Yasa | اليسع |
| 21 | Yunus | يونس |
| 22 | Zakariya | زكريا |
| 23 | Yahya | يحيى |
| 24 | Isa | عيسى |
| 25 | Muhammad ﷺ | محمد |

**Coverage to check in each source** — Look for birth and family background, childhood, early life, society and historical circumstances, revelation, prophethood, the call to worship Allah, opposition and trials, miracles granted by Allah, major events, family and followers, and the final documented events of earthly life. Check Quran references, Hadith evidence, footnotes and scholarly citations. Use these criteria to evaluate books while retaining the original structure.

#### Candidate books and providers

| Provider and edition | Intended use | Checks before inclusion |
| --- | --- | --- |
| [International Islamic Publishing House — *Stories of the Prophets*](https://iiph.com/product/stories-of-the-prophets/) | First candidate for Adam through Isa. Ibn Kathir, translated by Husain Maqbool, revised second English edition, 624 pages in hardcover. | Map chapters to individual prophets. Record the depth of each account and any gaps. The publisher describes Muhammad's ﷺ biography as a separate work. |
| [Darussalam — *Stories of the Prophets*](https://darussalam.com/stories-of-the-prophets-darussalam/) | Alternative edition drawn from Ibn Kathir's *Al-Bidayah wan-Nihayah*. | Compare translation, editorial notes, references and coverage. Keep the two editions distinct and avoid duplicating downloads. |
| [Darussalam — *The Sealed Nectar*](https://darussalam.com/sealed-nectar-ar-raheequl-makhtum/) | Candidate detailed biography of Prophet Muhammad ﷺ by Safiur Rahman Al-Mubarakpuri. | Verify the edition and its rights. Connect it to Baraka's existing Seerah area while keeping the published work separate from the current series. |

Identify separately published short biographies and authorized editions in each supported language, including Amharic. No short edition has been selected yet. A publisher listing alone does not establish permission to embed a book or confirm the strength of every narration.

#### Reader and discovery tools

- Group **Islamic Essentials** (FEATURE-03), **Stories of the Prophets** (FEATURE-05) and **Stories of the Sahaba** (FEATURE-04) under **Islamic Library**. Share reading preferences, bookmarks and download management. Offer name search, a chapter list and **Continue reading**.
- Reuse the Sahaba reader's adjustable typography, spacing, margins, full-screen mode, light, parchment and dark themes, chapter navigation, bookmarks, private highlights and progress. Use geometric patterns and authorized landscape illustrations. Do not depict prophets.
- Offer offline downloads, optional authorized narration and optional daily reading reminders that open the saved passage.
- **Interactive timeline** — Browse documented events and their relationships. Show uncertainty explicitly and omit unsupported dates.
- **Family tree** — Explore established relationships with a source for each link. Leave gaps where the evidence is insufficient.
- **Historical map** — Explore sourced locations and related chapters. Distinguish established places from approximate or disputed locations. Avoid precise markers for unknown sites.

#### Implementation method

1. **Approve content by edition.** Extend the FEATURE-03 source register with prophet, work, edition, language, author, translator, publisher, chapter coverage, references and scholarly review evidence. Track permission for display, formatting, offline copies, audio and artwork separately. Have a qualified reviewer assess report strength, including weaker or disputed historical accounts. Withhold editions that fail review.
2. **Preserve the text.** Import authorized material with stable prophet, edition, chapter and passage identifiers. Compare the complete rendered text and footnotes against the approved edition. Keep Baraka's navigation and branding separate. Add no generated stories, invented dialogue, historical details, abridgments or personal interpretations. Preserve source qualifications and keep different authors' accounts separate.
3. **Connect Quran passages.** Store verified surah and verse ranges against passage identifiers. Distinguish the author's citations from separately reviewed related passages. Validate each range and its relevance. Save the current edition, chapter and reading position before opening the existing Quran reader in `lib/screens/quran_screen.dart`. Reuse its translation, recitation and Tafsir controls. Restore the saved passage on return without changing the reader's previous Quran progress merely for opening a reference.
4. **Preserve Seerah progress.** Link Muhammad ﷺ to the existing Seerah series in `lib/screens/seerah.dart` and to any approved full biography as distinct choices. Preserve the 36 stories, 72 accompanying studies and existing progress in `lib/services/seerah_series.dart` and `lib/services/seerah_progress.dart`. Keep the new book's reading position and completion records independent.
5. **Build the historical tools from reviewed records.** For each event, relationship and location, store a source reference, evidence status and associated passage. Link each item back to the relevant reading. Support the same information in an accessible list and use contextual wording under FIX-10.
6. **Deliver content on demand.** Reuse the FEATURE-04 reader and the verified transfer logic in `lib/services/content_store.dart`. Offer individual accounts, approved collections and separate audio or map downloads. Show download sizes, reuse saved files, support pause and resume, and preserve the original reading position after an interruption. Follow FIX-01 and FIX-02 for unavailable content. Keep the biography readable if optional Quran resources are offline. Route reminders through FIX-08.

#### Acceptance checks

- Check all 25 entries against the coverage register. Verify that missing material, limited evidence and unavailable translations are represented accurately. Check original text, citations, review evidence and permissions for each published edition.
- Confirm that the detailed biography opens first when available. Verify independent progress for short and detailed editions and exact resume behavior after switching languages or restarting.
- Test reading with Quran links unused, then follow a single verse and a verse range. Check Arabic, translation, audio, Tafsir, offline fallback and return to the same biography passage. Confirm the original references remain visible.
- Verify that Seerah progress survives upgrades. Reading a new biography must not mark existing stories or studies complete.
- Check timeline, genealogy and map references for unsupported precision. Test large text, right-to-left layout, bookmarks, highlights, narration, reminders, interrupted downloads and offline reading. Verify the shared Android compatibility and compact APK size requirements.

### FEATURE-06 — In-Depth Seerah Library · የነቢዩ ሙሐመድ ﷺ ዝርዝር የሕይወት ታሪክ

**Agreed on 2026-12-18. Status — In progress, publication blocked.** The app side is built and tested. Nothing is published, because no edition has recorded permission or a completed review. The proposed books still require edition-specific scholarly review and permission for digital use.

**User need** — Study the life of Prophet Muhammad ﷺ in depth through complete published works inside Baraka. Readers choose an author and follow that author's account across chapters and volumes. Baraka provides the reading experience and preserves the authorized text.

#### Preserve the existing Seerah feature

Keep the current Seerah entry point, screens, navigation, 36 stories, 72 accompanying studies, daily sessions, bookmarks, reminders, offline access and progress exactly as they are. Add **Seerah Library** as a separate destination in the Islamic Library. Readers who open the current Seerah feature should continue directly into the same experience without a new selection screen.

Under Prophet Muhammad ﷺ in FEATURE-05, offer **Daily Stories** for the existing series and **Seerah Library** for complete books. Both paths to the book library must share the same catalog, downloads, notes and reading positions. Reading or removing a book must never change the existing series.

#### Candidate books and providers

| Book and author | Provider and edition | Recommended use |
| --- | --- | --- |
| *The Noble Life of the Prophet ﷺ* — Dr. Ali Muhammad As-Sallabi | [Darussalam, three-volume set](https://darussalam.com/the-noble-life-of-the-prophet-3-vol-set/), 2,024 pages in the listed edition | Primary candidate for advanced study. Preserve the author's explanations, evidence and lessons alongside the historical account. |
| *The Sealed Nectar* (*Ar-Raheeq Al-Makhtum*, الرحيق المختوم) — Safiur Rahman Al-Mubarakpuri | [Darussalam](https://darussalam.com/sealed-nectar-ar-raheequl-makhtum/) | Recommended starting point for general readers. Use the same approved edition linked from FEATURE-05. |
| *Biography of the Prophet ﷺ* — Shaykh Abdullah ibn Muhammad ibn Abdul-Wahhab | [Darussalam Store, two-volume set](https://darussalamstore.com/products/biography-of-the-prophet-2-volume-set-shaykh-abdullah), translated by Sameh Strauch | Additional chronological account available as an independent work. |

These listings identify editions to evaluate. Confirm the rights holder and obtain authorized digital files before embedding any book. Check each language edition, including Amharic, and each audio recording separately.

#### Coverage to evaluate

Use the following checklist when comparing editions. Preserve the original tables of contents and chapter order. Leave any gaps in an individual account intact.

| Period or theme | Topics |
| --- | --- |
| Background and early life | Arabia before Islam, ancestry, birth, childhood, youth and marriage to Khadijah (RA). |
| Revelation and the Makkan years | First revelation, early invitation to Islam, persecution, migration to Abyssinia, the Year of Sorrow, Isra and Mi'raj. |
| Hijrah and the Madinan years | Migration to Madinah, establishment of the Muslim community, major battles and expeditions, the Treaty of Hudaybiyyah and the conquest of Makkah. |
| Personal and public life | Family life, character, leadership and diplomacy. |
| Final period | Farewell pilgrimage, final illness and passing. |

#### Reading and study experience

- Lead with **Continue reading** showing the exact book, volume, chapter and progress. List available editions by title, author, language and volume count. Keep publisher, translator, edition and attribution accessible through **About this book**.
- Provide the full table of contents, volume and chapter navigation, full-book search, adjustable typography, reading themes and distraction-free reading. Preserve original citations, footnotes, scholarly explanations and qualifications.
- Let readers bookmark passages, highlight text and write private notes. Keep annotations separate from published text and retain them across restarts.
- Offer optional links from verified references to Quran passages and Hadith. Let readers return to the same paragraph after exploring a reference. Provide historical timelines and maps only for reviewed events and locations, with source references and uncertainty clearly indicated.
- Offer authorized translated editions and audio where available. Let readers download a chapter, volume or complete work where the edition's permissions allow. Display the size and offline availability of each choice.

#### Implementation method

1. **Approve each edition.** Extend the FEATURE-03 source register with book, edition, publisher, author, translator, language, volume list, source URL, copyright holder and review evidence. Verify permission for in-app display, reformatting, search indexing, offline storage, chapter distribution and audio. Ask a qualified reviewer to check narrations, citations and scholarly qualifications before release.
2. **Import each book independently.** Use publisher-authorized files. Give each work, edition, volume, chapter, passage and footnote a stable identifier. Compare the imported book against the complete approved edition. Preserve the original wording and order. Never generate a Seerah narrative, combine authors, fill gaps, invent dialogue or add Baraka interpretations. Keep branding and navigation outside the text.
3. **Keep the current series independent.** Add a dedicated library route and separate book storage. Leave the current series in `lib/screens/seerah.dart`, `lib/services/seerah_series.dart`, `lib/services/seerah_progress.dart` and `assets/data/seerah.txt` unchanged. Reuse the FEATURE-04 reader and the FEATURE-05 book identifiers. Both library entry points must open the same edition without duplicating files or progress.
4. **Implement study tools.** Index permitted text by edition and volume. Link search results, bookmarks, highlights, notes and reading positions to stable passage identifiers. Preserve the position after font changes. Distinguish search of downloaded chapters from full-book results when only part of a work is available offline.
5. **Connect verified references.** Map original citations to checked Quran verse ranges or Hadith collection and report identifiers. Retain the printed reference when no reliable match exists. Save the reader's place before navigation. Reuse FEATURE-05 timeline and map records without inserting editorial material into the book.
6. **Manage offline content.** Reuse the verified transfer logic in `lib/services/content_store.dart` and FIX-01/02 for missing downloads. Group chapters by volume and edition, reuse downloaded chapters, and support pause, resume, retry and removal. Keep recordings optional. Verify replacements before switching editions. Preserve personal notes, bookmarks and progress when files are removed.

#### Acceptance checks

- Compare fresh installs and upgrades against the current Seerah experience. Verify the same entry point, all 36 stories, all 72 studies, session schedule, reminders, bookmarks, offline access, completion history and resume position. Repeat after downloading, reading, finishing and deleting a library book.
- Open the same book from Islamic Library and FEATURE-05. Verify that the download, chapter position, bookmarks and notes are shared across both routes. Verify independent progress across different works and editions.
- Compare every published volume against its approved source, including chapter order, wording, footnotes and references. Exclude editions and media that lack review or permissions.
- Test search, chapter and volume transitions, reference navigation and return, large text, right-to-left layout, Amharic text, reading themes, notes and audio where available.
- Test individual chapter, volume and complete-book downloads, interrupted transfers, offline restarts and removal. Verify Android 8 compatibility and the compact initial APK size target.

### FEATURE-07 — Daily Baraka Streak

**Agreed on 2026-12-18. Status — In progress.** Built and tested. Language review and checks on physical phones remain. Includes optional streak freezes.

**User need** — Encourage a consistent daily routine across Baraka. Completing any one eligible activity earns one active day. A reader can participate without a Khatama plan. Keep the existing Khatama reading streak, history and reminders independent.

#### What counts toward today

| Activity | Daily qualification |
| --- | --- |
| Quran reading | Complete one page, with or without a plan. |
| Quran listening | Accumulate five minutes of actual playback during the local day. |
| Morning Adhkar | Complete the morning session. |
| Evening Adhkar | Complete the evening session. Either session qualifies on its own. |
| Tasbih | Complete a counting target. |
| Salah | Mark a prayer as completed. |
| Hadith | Finish reading one complete Hadith. |
| Tafsir | Complete a reading session. |
| Seerah | Complete one existing episode or a reading session in the Seerah Library (FEATURE-06). |
| Islamic Essentials (FEATURE-03) | Complete a lesson. |
| Stories of the Sahaba (FEATURE-04) | Complete a reading session. |
| Stories of the Prophets (FEATURE-05) | Complete a reading session. |
| Salatul Layl | Mark the night prayer as completed. |

Count each local calendar date once, even if the reader completes several activities. Keep the activity breakdown for private statistics. Opening the app, viewing a reminder, dismissing it, starting a download or opening a page alone earns no credit. For readers without an existing completion signal, offer an explicit **Finish reading** action at the end of the passage or session.

#### Home, calendar and reminders

- Show the current streak, a seven-day activity strip, today's status and **Choose an activity** on Home. After the first completion of the day, update the card and show a brief message such as “MashaAllah! Today's activity is complete. May Allah accept your good deeds.”
- Show current and longest streaks, total active days, completed activities, weekly and monthly consistency, a monthly calendar, earned milestones and the available freeze balance. Distinguish active, protected, missed and pending dates using labels and symbols as well as color. Use actual active days for consistency percentages.
- Let readers choose reminder times, enable or disable each reminder, or turn off all streak notifications. Offer an optional morning invitation, a gentle reminder after Maghrib and an optional final reminder before bedtime. Send only while the current day is incomplete. Cancel the day's remaining reminders immediately after completion.
- Example reminder — “A few minutes of Quran reading or Dhikr can complete today's goal.” Offer **Read Quran** and **Open Adhkar**. Follow FIX-08 so each action opens the appropriate screen, including when Baraka was closed.
- If an unprotected day is missed, retain the reader's history and personal best. Use encouraging wording such as “Every day is a new beginning. Your previous streak was 24 days. Let's begin again today.”

#### Optional streak protection

Readers can enable or disable **Streak Freeze**. When enabled, earn one freeze for each full block of seven consecutive active days. Hold at most two at once. Apply one available freeze automatically to each missed day after that local day ends, while a streak is active. Never consume a freeze for today while there is still time to participate.

**Counting convention for implementation** — A protected day holds the current streak count steady. It adds no active day, completed worship, milestone credit or progress toward earning another freeze. A protected or missed day breaks the seven-day earning sequence. With protection off or no freeze available, a missed day ends the streak. The next qualifying activity starts a new streak at one.

For example, after seven active days a reader has a streak of seven and one freeze. If day eight is missed with protection enabled, it appears as protected and the balance falls to zero. Completing an activity on day nine advances the streak to eight. The calendar shows eight active days and one protected day.

#### Milestones and privacy

| Active days in the streak | Badge |
| --- | --- |
| 3 | A Beautiful Beginning |
| 7 | One Week of Consistency |
| 14 | Building a Habit |
| 30 | One Month of Commitment |
| 60 | Growing Stronger |
| 100 | 100 Days of Consistency |
| 180 | Half-Year Journey |
| 365 | A Year of Consistency |

Use private, Islamic-themed badges and subtle celebrations that respect reduced-motion settings. Allow readers to hide the display or disable tracking. Keep activity records private. Exclude public leaderboards, competition over worship, financial incentives, guilt-based reminders and claims about divine rewards or a person's faith. Apply FIX-10 to calendar labels, milestones, reminders and messages.

#### Implementation method

1. **Connect completion events.** Add a shared streak service that consumes successfully saved activity completions. Reuse `lib/services/daily_checklist.dart`, individual Adhkar session records, Quran page completions, `lib/services/listening.dart` and `lib/services/seerah_progress.dart`. Include a separate completion event for each new library reader as it ships. Count either Adhkar session independently of the combined checklist item. Exclude pauses, buffering and seeking from listening time.
2. **Keep a private offline record.** Store versioned records by local calendar date with stable activity identifiers, completion references and listening duration. Deduplicate repeated events, including a completion reported by both a session and a checklist. Preserve the date recorded at completion. Recalculate a day's eligibility if a user corrects an entry, keeping the day active if another qualifying activity remains.
3. **Calculate streaks and freezes.** Process closed dates in order on startup, resume, date change and completion. Handle multiple days away, midnight, daylight saving and time-zone changes. Record freeze awards and use by date so reopening the app cannot spend or award a freeze twice. Respect the protection setting in effect on the missed date. Keep active totals, streaks, freeze balances and awarded milestones consistent after corrections.
4. **Integrate reminders and the interface.** Update Home and statistics from the saved records. Use `lib/services/notification_service.dart` to schedule and cancel only streak reminders. Recheck eligibility before delivery, respect notification permissions, and keep reminders independent of Khatama, Adhkar and prayer alerts. Disabling streak tracking stops streak reminders and leaves the underlying worship records intact.
5. **Preserve history.** Include daily records, the freeze history, milestone state and preferences in Baraka's existing backup and restore flow. Rebuild derived totals after restore without duplicating credits, celebrations or alerts. Keep the feature usable offline.

#### Acceptance checks

- Test every qualifying activity alone, then several on one day. Verify one streak increment and one celebration. Check 4 minutes 59 seconds versus 5 minutes of listening, paused playback, a midnight boundary and repeated completion events.
- Verify seven active days earn one freeze and fourteen earn two. Confirm the two-freeze cap, the day-eight example, consecutive missed dates, protection disabled, an empty balance and recovery after a missed day. Confirm freezes never create prayer, reading or other activity records.
- Verify all eight milestones, the monthly calendar and consistency totals. Test undoing the only completion versus undoing one of several. A pending day must remain open until local midnight.
- Check that completion cancels remaining reminders, notification actions open the right destination and disabled or denied notifications stay silent. Verify hidden and disabled states, privacy and reduced motion.
- Test offline use, several days away, restart, time-zone changes and backup restoration. Verify that Khatama streaks, Seerah progress and existing reminders remain independent.

### Entry template

- **ID, title and agreement date**
- **User need** — Who benefits and what they want to accomplish.
- **Agreed experience** — How users find and use the feature, including the wording and offline behavior.
- **Implementation method** — Screens, services, content sources, storage, dependencies and error handling.
- **Content checks** — Record attribution, permissions and review evidence for religious content. Identify anything still pending.
- **Acceptance checks** — Specific outcomes to test, including impact on existing features.
- **Status** — Agreed, in progress, blocked or verified. Record test results when verified.

## Shared requirements for fixes and new features

Preserve existing features, Android 8 and above support, and the compact APK target of less than 20,000,000 bytes per processor. Keep saved content accessible offline and preserve download progress, pause and resume. Maintain accurate attribution and review information.
