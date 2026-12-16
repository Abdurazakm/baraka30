import 'language_catalog.dart' show AppLanguage;

class TourCopy {
  const TourCopy._({
    required this.titles,
    required this.descriptions,
    required this.skip,
    required this.next,
    required this.start,
    required this.back,
    required this.tour,
    required this.done,
  });

  final List<String> titles;
  final List<String> descriptions;
  final String skip, next, start, back, tour, done;

  static TourCopy forLanguage(AppLanguage language) => switch (language) {
    AppLanguage.english => const TourCopy._(
      titles: ['Time for prayer', 'The Quran, offline', 'Daily remembrance'],
      descriptions: [
        'See prayer times for your city, set reminders, and find the Qibla wherever you are.',
        'Read all 604 pages without internet. Save your place with a bookmark.',
        'Follow morning and evening adhkar and count each dhikr with the digital tasbih.',
      ],
      skip: 'Skip',
      next: 'Continue',
      start: 'Set up Baraka',
      back: 'Back',
      tour: 'Explore Baraka',
      done: 'Done',
    ),
    AppLanguage.amharic => const TourCopy._(
      titles: ['የሰላት ጊዜ', 'ቁርአን ያለ ኢንተርኔት', 'ዕለታዊ አዝካር'],
      descriptions: [
        'የከተማዎን የሰላት ሰዓቶች ይመልከቱ፣ ማስታወሻ ያዘጋጁ፣ የትም ቢሆኑ የቂብላን አቅጣጫ ያግኙ።',
        'ሁሉንም 604 ገጾች ያለ ኢንተርኔት ያንብቡ። በገጹ ላይ ዕልባት ያድርጉና ካቆሙበት ይቀጥሉ።',
        'የጠዋትና የማታ አዝካርን ያንብቡ። እያንዳንዱን ዚክር በዲጂታል ተስቢህ ይቁጠሩ።',
      ],
      skip: 'ዝለል',
      next: 'ቀጥል',
      start: 'Barakaን አዋቅር',
      back: 'ተመለስ',
      tour: 'Barakaን ይወቁ',
      done: 'ተጠናቋል',
    ),
    AppLanguage.arabic => const TourCopy._(
      titles: ['مواقيت الصلاة', 'القرآن دون إنترنت', 'أذكارك اليومية'],
      descriptions: [
        'تعرّف على مواقيت الصلاة في مدينتك، واضبط التنبيهات، وحدّد اتجاه القبلة أينما كنت.',
        'اقرأ صفحات المصحف الـ٦٠٤ دون إنترنت. ضع علامة على الصفحة لتتابع القراءة من حيث توقفت.',
        'اقرأ أذكار الصباح والمساء، واستخدم المسبحة الإلكترونية لعدّ تكرارات كل ذكر.',
      ],
      skip: 'تخطّ',
      next: 'متابعة',
      start: 'إعداد بركة',
      back: 'رجوع',
      tour: 'اكتشف بركة',
      done: 'تم',
    ),
    AppLanguage.oromo => const TourCopy._(
      titles: [
        'Yeroo salaataa',
        'Qurʼaana interneetii malee',
        'Azkaara guyyaa',
      ],
      descriptions: [
        'Yeroo salaataa magaalaa keetii ilaali, yaadachiisa qopheessi, bakka jirtu hundatti kallattii Qiblaa argadhu.',
        'Fuulota 604 hunda interneetii malee dubbisi. Fuula irratti mallattoo kaaʼiitii bakka dhaabdetti itti fufi.',
        'Azkaara ganamaa fi galgalaa dubbisi. Zikrii hunda tasbii dijitaalaatiin lakkaaʼi.',
      ],
      skip: 'Darbi',
      next: 'Itti fufi',
      start: 'Baraka qopheessi',
      back: 'Duubatti',
      tour: 'Baraka beeki',
      done: 'Xumuri',
    ),
    AppLanguage.tigrinya => const TourCopy._(
      titles: ['ግዜ ሰላት', 'ቁርኣን ብዘይ ኢንተርነት', 'ዕለታዊ ኣዝካር'],
      descriptions: [
        'ሰዓታት ሰላት ከተማኻ ርአ፣ መዘኻኸሪ ኣዳሉ፣ ኣብ ዝሃለኻ ሃሉ ኣንፈት ቂብላ ርኸብ።',
        'ንኹሎም 604 ገጻት ብዘይ ኢንተርነት ኣንብብ። ኣብቲ ገጽ ምልክት ግበር እሞ ካብቲ ዘቋረጽካሉ ቀጽል።',
        'ኣዝካር ንግሆን ምሸትን ኣንብብ። ነፍሲ ወከፍ ዚክሪ ብዲጂታላዊ ተስቢሕ ቁጸር።',
      ],
      skip: 'ሕለፍ',
      next: 'ቀጽል',
      start: 'Baraka ኣዳሉ',
      back: 'ተመለስ',
      tour: 'ምስ Baraka ተላለ',
      done: 'ተዛዚሙ',
    ),
    AppLanguage.somali => const TourCopy._(
      titles: [
        'Waqtiyada salaadda',
        'Quraanka internet laʼaan',
        'Adkaarta maalinlaha ah',
      ],
      descriptions: [
        'Eeg waqtiyada salaadda ee magaaladaada, deji xusuusino, oo hel jihada Qiblada meel kasta oo aad joogto.',
        'Akhri dhammaan 604 bog internet laʼaan. Calaamadee bogga oo ka sii wad halkii aad ku hakatay.',
        'Akhri adkaarta subaxda iyo fiidka. Ku tiri dikri kasta tusbaxa dijitaalka ah.',
      ],
      skip: 'Ka bood',
      next: 'Sii wad',
      start: 'Deji Baraka',
      back: 'Dib u noqo',
      tour: 'Baro Baraka',
      done: 'Dhammee',
    ),
  };
}
