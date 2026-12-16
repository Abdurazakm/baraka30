// Chapter IDs follow the order of the offline edition. Each of the three
// groups selects relevant entries from the chapter bibliography, before
// splitting compound hadith citations. These are reading links, not grades.
const passageLinks = [
  ['02', '2', '1'],
  ['1', '0', '2'],
  ['123', '2', '0'],
  ['0', '01', '1'],
  ['12', '012', '12'],
  ['02', '3', '1'],
  ['02', '12', '01'],
  ['1', '1', '012'],
  ['2', '01', '0'],
  ['01', '01', '0'],
  ['012', '01', '01'],
  ['012', '12', '12'],
  ['01', '01', '01'],
  ['1', '1', '01'],
  ['0', '0', '01'],
  ['0', '1', '2'],
  ['02', '0', '12'],
  ['01', '02', '13'],
  ['01', '02', '0'],
  ['02', '0', '012'],
  ['012', '0', '012'],
  ['1', '01', '01'],
  ['01', '1', '01'],
  ['0', '0', '01'],
  ['0', '1', '02'],
  ['0', '12', '12'],
  ['12', '12', '012'],
  ['2', '02', '12'],
  ['0', '012', '01'],
  ['01', '01', '0'],
  ['0', '0', '01'],
  ['01', '0', '0'],
  ['1', '0', '01'],
  ['0', '0', '1'],
  ['1', '1', '01'],
  ['2', '23', '014'],
];
const extraSources = <int, List<String>>{
  2: ['Muslim 1162b'],
  17: ['Quran 8:1'],
  18: ['Quran 3:144'],
  35: ['Bukhari 3'],
};

List<String> seerahBibliography(int id, String raw) => [
  ...raw.split(' • '),
  ...?extraSources[id],
];
List<String> passageSources(int id, String raw, int paragraph) {
  final all = seerahBibliography(id, raw);
  if (id >= passageLinks.length || paragraph >= 3) return all;
  return [
    for (final index in passageLinks[id][paragraph].split('').map(int.parse))
      if (index < all.length) all[index],
  ];
}

typedef SeerahTopic = ({String name, String ar, String am, List<int> ids});
const virtues = <SeerahTopic>[
  (name: 'Mercy', ar: 'الرحمة', am: 'ምሕረት', ids: [2, 10, 18, 21, 29]),
  (name: 'Patience', ar: 'الصبر', am: 'ትዕግሥት', ids: [7, 9, 10, 19, 22, 26]),
  (
    name: 'Trust in Allah',
    ar: 'التوكل',
    am: 'ተወኩል',
    ids: [0, 4, 13, 17, 20, 25],
  ),
  (name: 'Honesty', ar: 'الصدق', am: 'እውነተኝነት', ids: [3, 6, 21, 26, 35]),
  (name: 'Generosity', ar: 'الكرم', am: 'ልግስና', ids: [0, 4, 8, 15, 16, 21, 25]),
  (name: 'Family', ar: 'الأسرة', am: 'ቤተሰብ', ids: [0, 2, 3, 4, 9, 13, 29, 30]),
  (
    name: 'Leadership',
    ar: 'القيادة',
    am: 'አመራር',
    ids: [12, 14, 15, 18, 22, 27, 28, 31, 32, 33, 34],
  ),
  (name: 'Prayer', ar: 'الصلاة', am: 'ሶላት', ids: [0, 5, 11, 14, 16, 30]),
  (
    name: 'Learning',
    ar: 'العلم',
    am: 'ዕውቀት',
    ids: [4, 5, 12, 19, 27, 28, 31, 33, 35],
  ),
];
const seerahEras = <SeerahTopic>[
  (name: 'Origins', ar: 'الجذور', am: 'መነሻ', ids: [0, 1, 2, 3]),
  (name: 'Makkah', ar: 'مكة', am: 'መካ', ids: [4, 5, 6, 7, 8, 9, 10, 11, 12]),
  (name: 'Hijrah', ar: 'الهجرة', am: 'ሂጅራ', ids: [13, 14]),
  (
    name: 'Madinah',
    ar: 'المدينة',
    am: 'መዲና',
    ids: [15, 16, 17, 18, 19, 20, 21],
  ),
  (
    name: 'Treaties & delegations',
    ar: 'العهود والوفود',
    am: 'ስምምነቶችና ልዑካን',
    ids: [22, 23, 24, 25, 26, 27],
  ),
  (name: 'Farewell', ar: 'الوداع', am: 'ስንብት', ids: [28, 29, 30]),
  (
    name: 'Early caliphates & legacy',
    ar: 'الخلفاء والإرث',
    am: 'ኸሊፋዎችና ቅርስ',
    ids: [31, 32, 33, 34, 35],
  ),
];

// Brief biographical sketches paraphrased from the linked chapters.
const companions = <(SeerahTopic, String)>[
  (
    (
      name: 'Khadijah bint Khuwaylid',
      ar: 'خديجة بنت خويلد',
      am: 'ኸዲጃ ቢንት ኹወይሊድ',
      ids: [3, 4, 5, 9],
    ),
    'The Prophet’s wife and one of the first believers. After Hira she reassured him by recalling his kindness to others, then accompanied him to Waraqah.',
  ),
  (
    (
      name: 'Abu Bakr',
      ar: 'أبو بكر',
      am: 'አቡበክር',
      ids: [5, 7, 13, 21, 27, 30, 31],
    ),
    'An early believer who accompanied the Prophet ﷺ on the Hijrah. Later, as caliph, he entrusted Zayd with gathering the Quran.',
  ),
  (
    (name: 'Aishah', ar: 'عائشة', am: 'ዓኢሻ', ids: [4, 10, 13, 21, 29, 30]),
    'The Prophet’s wife and narrator of accounts of revelation, migration and life at home. She also told her own story of the slander in Madinah.',
  ),
  (
    (
      name: 'Jaʿfar ibn Abi Talib',
      ar: 'جعفر بن أبي طالب',
      am: 'ጃዕፈር ኢብን አቢ ጧሊብ',
      ids: [8, 23, 24],
    ),
    'The early biographies describe him speaking for the emigrants in Abyssinia. He returned around the time of Khaybar and later died at Muʾtah.',
  ),
  (
    (name: 'Umm Salamah', ar: 'أم سلمة', am: 'ኡሙ ሰለማ', ids: [22]),
    'At Hudaybiyyah, when the pilgrims struggled to accept returning home, she advised the Prophet ﷺ to show them what to do by his own example.',
  ),
  (
    (
      name: 'Umar ibn al-Khattab',
      ar: 'عمر بن الخطاب',
      am: 'ዑመር ኢብን አልኸጧብ',
      ids: [17, 31, 32],
    ),
    'He remembered the Prophet’s supplication at Badr and urged Abu Bakr to gather the Quran. His own caliphate brought new responsibilities of government.',
  ),
  (
    (
      name: 'Zayd ibn Thabit',
      ar: 'زيد بن ثابت',
      am: 'ዘይድ ኢብን ሣቢት',
      ids: [31, 33],
    ),
    'He gathered Quranic material under Abu Bakr. Later he served on the committee that prepared copies under Uthman.',
  ),
  (
    (
      name: 'Uthman ibn Affan',
      ar: 'عثمان بن عفان',
      am: 'ዑሥማን ኢብን ዐፋን',
      ids: [33, 34],
    ),
    'As caliph he borrowed the sheets kept by Hafsah and commissioned copies of the Quran. The disputes of his final years shaped the next period.',
  ),
  (
    (
      name: 'Ali ibn Abi Talib',
      ar: 'علي بن أبي طالب',
      am: 'ዐሊ ኢብን አቢ ጧሊብ',
      ids: [5, 34],
    ),
    'Among the earliest believers, he later became caliph after Uthman. He governed from Kufa during a period of division.',
  ),
  (
    (
      name: 'Asma bint Umays',
      ar: 'أسماء بنت عميس',
      am: 'አስማእ ቢንት ዑመይስ',
      ids: [8],
    ),
    'She spoke about the hardship of living far from home in Abyssinia. Her question brought recognition of the emigrants’ two migrations.',
  ),
];

const reflectionPrompts = [
  'How might you help a newcomer feel at home?',
  'Which everyday blessing do you tend to overlook?',
  'How could you give a person asking for help a dignified hearing?',
  'How can you stay loyal to a family friend?',
  'What act of kindness could you remind a worried friend of?',
  'When can you make space for quiet recitation?',
  'How can you speak honestly and gently at the same time?',
  'How could you support someone who feels alone?',
  'What might a newcomer miss about their former home?',
  'How could you remember someone you have lost?',
  'What would it mean to keep hoping for someone who hurt you?',
  'How could you bring more attention to one prayer today?',
  'Who helped you learn before you felt ready?',
  'What preparation can you make while relying on Allah?',
  'What makes a shared space welcoming?',
  'How can you ask someone what help they actually need?',
  'How do you respond to a change in a familiar routine?',
  'What disagreement could you help resolve?',
  'Whose voice should still be heard after a mistake?',
  'How could you honour someone who taught you?',
  'How could you keep a promise when things are difficult?',
  'What can you do before passing on a story about someone?',
  'When could a quiet example help more than another instruction?',
  'What would you ask someone returning from a long absence?',
  'What does returning home mean to you?',
  'How could you show appreciation to someone who feels overlooked?',
  'When is telling the truth most difficult for you?',
  'How do you make space for a visitor to ask questions?',
  'What have you learned by watching someone practise?',
  'How might you make room for grief in your family?',
  'What helps you stay grounded through a loss?',
  'Which piece of knowledge could you help preserve?',
  'Which event marks a turning point in your own learning?',
  'How can you check the accuracy of something you copy?',
  'What small step could help reconcile two people?',
  'Which question from this chapter would you ask a qualified teacher?',
];
