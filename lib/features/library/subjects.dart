import 'package:flutter/material.dart';

/// Destinations in the Islamic Library. Names are stored with user records.
enum LibraryArea {
  essentials(
    'Islamic Essentials',
    'Learn the foundations, follow worship guidance and find answers.',
    Icons.school_outlined,
  ),
  prophets(
    'Stories of the Prophets',
    'Published accounts of the 25 prophets named in the Quran.',
    Icons.auto_stories_outlined,
  ),
  sahaba(
    'Stories of the Sahaba',
    'Published lives of the Companions of the Prophet ﷺ.',
    Icons.groups_2_outlined,
  ),
  seerah(
    'Seerah Library',
    'Complete published works on the life of the Prophet ﷺ.',
    Icons.local_library_outlined,
  );

  const LibraryArea(this.label, this.detail, this.icon);
  final String label, detail;
  final IconData icon;
}

/// A place in an index. It is navigation only and contains no teaching.
class LibrarySubject {
  const LibrarySubject(
    this.id,
    this.title, {
    this.arabic,
    this.detail,
    this.keywords = '',
    this.related = const [],
  });
  final String id, title;
  final String? arabic, detail;

  /// Search spellings. Never shown as content.
  final String keywords;
  final List<String> related;
}

/// Ways into the same lessons. A lesson belongs to a topic, not to a section,
/// so progress follows the reader from any of them.
enum EssentialsSection {
  start('Start Learning', Icons.route_outlined),
  worship('Worship Guide', Icons.mosque_outlined),
  daily('Daily Muslim Life', Icons.home_outlined),
  questions('What Should I Do?', Icons.help_outline),
  mine('My Learning', Icons.bookmark_border);

  const EssentialsSection(this.label, this.icon);
  final String label;
  final IconData icon;

  List<LibrarySubject> get subjects => switch (this) {
    start => essentialTopics,
    worship => [for (final id in _worship) essentialTopic(id)],
    daily => [for (final id in _daily) essentialTopic(id)],
    questions => essentialQuestions,
    mine => const [],
  };
}

const _worship = ['taharah', 'salah', 'fasting', 'zakat', 'hajj', 'situations'];
const _daily = ['daily', 'halal', 'family', 'heart', 'calendar', 'hereafter'];

LibrarySubject essentialTopic(String id) =>
    essentialTopics.firstWhere((s) => s.id == id);

/// The agreed curriculum, in its agreed order. Descriptions list the subjects
/// each topic is meant to cover once reviewed lessons exist.
const essentialTopics = [
  LibrarySubject(
    'aqeedah',
    'Aqeedah',
    arabic: 'العقيدة',
    detail: 'Tawheed, Shirk, the six pillars of Iman, Qadar and Nifaq',
    keywords: 'belief faith creed aqidah tauhid tawhid iman eeman',
  ),
  LibrarySubject(
    'islam',
    'Understanding Islam',
    arabic: 'الإسلام',
    detail: 'Shahadah, the five pillars, Islam, Iman and Ihsan',
    keywords: 'shahada testimony five pillars new muslim convert',
  ),
  LibrarySubject(
    'taharah',
    'Taharah',
    arabic: 'الطهارة',
    detail: 'Purification, Wudu, what invalidates it, Ghusl and Tayammum',
    keywords: 'wudu wudhu ablution purity najasah ghusl bath tayammum',
  ),
  LibrarySubject(
    'salah',
    'Salah',
    arabic: 'الصلاة',
    detail: 'Conditions, pillars, obligations, Sunnah and common mistakes',
    keywords: 'prayer namaz salat solat rakah ruku sujud pray',
  ),
  LibrarySubject(
    'fasting',
    'Fasting',
    arabic: 'الصيام',
    detail: 'Ramadan, voluntary fasting, exemptions, Qada and Kaffarah',
    keywords: 'sawm siyam ramadan fast iftar suhoor kaffara qadha',
  ),
  LibrarySubject(
    'zakat',
    'Zakat',
    arabic: 'الزكاة',
    detail: 'Conditions, Nisab, calculation, recipients and Zakat al-Fitr',
    keywords: 'zakah charity alms nisab fitr fitrah sadaqah',
  ),
  LibrarySubject(
    'hajj',
    'Hajj and Umrah',
    arabic: 'الحج والعمرة',
    detail: 'Requirements, preparation, rituals, restrictions and mistakes',
    keywords: 'pilgrimage umra ihram tawaf makkah haj',
  ),
  LibrarySubject(
    'situations',
    'Special situations in worship',
    detail: 'Sujud as-Sahw, travel, illness, missed prayers and other prayers',
    keywords:
        'forgot doubt late congregation travel qasr sick missed qada socks masah jumuah friday eid witr duha tahajjud istikhara janazah',
  ),
  LibrarySubject(
    'daily',
    'Everyday Muslim life',
    detail:
        'Food, sleep, home, mosque, visiting, hygiene, travel and greetings',
    keywords: 'manners adab etiquette salam neighbour guest clothing sneeze',
  ),
  LibrarySubject(
    'halal',
    'Halal and Haram',
    arabic: 'الحلال والحرام',
    detail: 'Food, earnings, Riba, debts, honesty, speech and oaths',
    keywords: 'interest usury business loan bribe gambling backbiting gheebah',
  ),
  LibrarySubject(
    'family',
    'Family and relationships',
    detail:
        "Parents, marriage, children, divorce, inheritance and women's purification",
    keywords: 'nikah spouse husband wife talaq menstruation haid nifas orphan',
  ),
  LibrarySubject(
    'heart',
    'Spiritual development',
    detail: "Ikhlas, Taqwa, Tawakkul, Sabr, Shukr, Tawbah, Khushu and Du'a",
    keywords:
        'sincerity patience gratitude repent repentance anger envy pride riya',
  ),
  LibrarySubject(
    'calendar',
    'Islamic calendar and special occasions',
    detail: 'Fridays, Ramadan, Laylat al-Qadr, Arafah, Ashura, Eid and Udhiyah',
    keywords: 'dhul hijjah shawwal white days bid qurbani sacrifice hijri',
  ),
  LibrarySubject(
    'hereafter',
    'Death and the Hereafter',
    arabic: 'الآخرة',
    detail: 'Wills, funerals, burial, Barzakh, resurrection and accountability',
    keywords: 'akhirah janazah grave will wasiyyah jannah jahannam paradise',
  ),
  LibrarySubject(
    'sources',
    'Understanding the Quran and Sunnah',
    detail: 'Quran etiquette, Tajweed, short Surahs, Hadith and the Madhhabs',
    keywords:
        'fatihah tajwid sunnah hadith madhab hanafi maliki shafii hanbali',
  ),
];

/// The agreed questions. Each opens a reviewed answer when one exists. The
/// related topics are for browsing and never stand in for a ruling.
const essentialQuestions = [
  LibrarySubject(
    'q.rakah-count',
    "I forgot how many Rak'ahs I prayed. What should I do?",
    keywords: 'forgot rakah rakat count doubt sahw lost number prayed',
    related: ['situations', 'salah'],
  ),
  LibrarySubject(
    'q.missed-fajr',
    'I overslept and missed Fajr. What should I do when I wake up?',
    keywords: 'overslept sleep late fajr fajar subh missed wake',
    related: ['situations', 'salah'],
  ),
  LibrarySubject(
    'q.ate-fasting',
    'I accidentally ate while fasting. What should I do next?',
    keywords: 'forgot ate drank eat drink accident fast fasting broke',
    related: ['fasting'],
  ),
  LibrarySubject(
    'q.joined-ruku',
    "I joined the Imam during Ruku. How do I count that Rak'ah?",
    keywords: 'late joined imam ruku bowing congregation masbuq rakah',
    related: ['situations', 'salah'],
  ),
  LibrarySubject(
    'q.no-water',
    'I cannot find water for Wudu. How can I prepare for prayer?',
    keywords: 'no water wudu tayammum dust purify',
    related: ['taharah', 'situations'],
  ),
  LibrarySubject(
    'q.travel-fasting',
    'I am travelling during Ramadan. What are my options for fasting?',
    keywords: 'travel traveller journey ramadan fast',
    related: ['fasting', 'situations'],
  ),
  LibrarySubject(
    'q.wudu-doubt',
    'I am unsure whether my Wudu is still valid. What should I do?',
    keywords: 'doubt unsure wudu broke valid waswas',
    related: ['taharah', 'situations'],
  ),
  LibrarySubject(
    'q.repent',
    'I want to repent for a past sin. Where do I begin?',
    keywords: 'repent tawbah sin forgive forgiveness sorry',
    related: ['heart'],
  ),
];

/// The 25 prophets named in the Quran, in the agreed browsing order. Some
/// historical sequences are uncertain.
const prophets = [
  LibrarySubject('adam', 'Adam', arabic: 'آدم'),
  LibrarySubject('idris', 'Idris', arabic: 'إدريس', keywords: 'idrees'),
  LibrarySubject('nuh', 'Nuh', arabic: 'نوح', keywords: 'noah nooh'),
  LibrarySubject('hud', 'Hud', arabic: 'هود', keywords: 'hood'),
  LibrarySubject('salih', 'Salih', arabic: 'صالح', keywords: 'saleh'),
  LibrarySubject(
    'ibrahim',
    'Ibrahim',
    arabic: 'إبراهيم',
    keywords: 'abraham ibraheem',
  ),
  LibrarySubject('lut', 'Lut', arabic: 'لوط', keywords: 'lot loot'),
  LibrarySubject(
    'ismail',
    'Ismail',
    arabic: 'إسماعيل',
    keywords: 'ishmael ismaeel',
  ),
  LibrarySubject('ishaq', 'Ishaq', arabic: 'إسحاق', keywords: 'isaac'),
  LibrarySubject('yaqub', 'Yaqub', arabic: 'يعقوب', keywords: 'jacob yaqoob'),
  LibrarySubject('yusuf', 'Yusuf', arabic: 'يوسف', keywords: 'joseph yousuf'),
  LibrarySubject('ayyub', 'Ayyub', arabic: 'أيوب', keywords: 'job ayoub'),
  LibrarySubject('shuayb', 'Shuayb', arabic: 'شعيب', keywords: 'shoaib'),
  LibrarySubject('musa', 'Musa', arabic: 'موسى', keywords: 'moses moosa'),
  LibrarySubject('harun', 'Harun', arabic: 'هارون', keywords: 'aaron haroon'),
  LibrarySubject(
    'dhul-kifl',
    'Dhul-Kifl',
    arabic: 'ذو الكفل',
    keywords: 'zul kifl dhulkifl',
  ),
  LibrarySubject('dawud', 'Dawud', arabic: 'داود', keywords: 'david dawood'),
  LibrarySubject(
    'sulayman',
    'Sulayman',
    arabic: 'سليمان',
    keywords: 'solomon suleiman',
  ),
  LibrarySubject('ilyas', 'Ilyas', arabic: 'إلياس', keywords: 'elijah elias'),
  LibrarySubject('al-yasa', 'Al-Yasa', arabic: 'اليسع', keywords: 'elisha'),
  LibrarySubject('yunus', 'Yunus', arabic: 'يونس', keywords: 'jonah younus'),
  LibrarySubject(
    'zakariya',
    'Zakariya',
    arabic: 'زكريا',
    keywords: 'zechariah zakaria',
  ),
  LibrarySubject('yahya', 'Yahya', arabic: 'يحيى', keywords: 'john'),
  LibrarySubject('isa', 'Isa', arabic: 'عيسى', keywords: 'jesus eesa'),
  LibrarySubject(
    'muhammad',
    'Muhammad ﷺ',
    arabic: 'محمد ﷺ',
    keywords: 'mohammed mohammad prophet seerah',
  ),
];

/// Shown before each name except where the honorific is already part of it.
const prophetHonorific = 'عليه السلام';

/// The agreed collections. Membership comes from reviewed records only, and
/// one Companion can belong to several.
enum CompanionGroup {
  caliphs('Rightly Guided Caliphs'),
  ten('The Ten Promised Paradise'),
  mothers('Mothers of the Believers'),
  women('Female Companions'),
  young('Young Companions'),
  scholars('Scholars'),
  nations('Companions from different nations'),
  ansar('The Ansar'),
  muhajirun('The Muhajirun');

  const CompanionGroup(this.label);
  final String label;
}

List<LibrarySubject> areaSubjects(LibraryArea area) => switch (area) {
  LibraryArea.essentials => [...essentialTopics, ...essentialQuestions],
  LibraryArea.prophets => prophets,
  // Companions and Seerah works come from the reviewed catalog.
  _ => const [],
};
