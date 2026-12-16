// Short, original companion readings. Each pair follows the same chapter in
// seerah.txt. The integer selects its zero-based evidence paragraph.
// These are editorial paraphrases and reflections, pending human review.
typedef CompanionReading = ({
  int paragraph,
  List<String> titles,
  List<String> text,
});
const companionReadings = <CompanionReading>[
  // Chapter 1
  (
    paragraph: 1,
    titles: ["A bird above the valley", "طائر فوق الوادي", "ከሸለቆው በላይ ያለ ወፍ"],
    text: [
      "Travellers from Jurhum noticed a bird circling. They knew its habit of staying near water. But water here? They sent people to look. When they found Zamzam, they asked Hajar for permission to settle nearby. The mother who had searched for another person now had a choice about welcoming a community.",
      "رأى قوم من جرهم طائرًا يحوم، وعرفوا أنه يألف الماء. فأين الماء هنا؟ أرسلوا من يستطلع، فلما وجدوا زمزم استأذنوا هاجر في النزول عندها. صار لمن بحثت عن أنيس رأي في استقبال جماعة.",
      "የጁርሁም ተጓዦች በውኃ አጠገብ የሚኖር ወፍ ሲያንዣብብ አዩ። እዚህ ውኃ አለ እንዴ? ሰዎችን ላኩ። ዘምዘምን ሲያገኙ በዚያ ለመኖር ሐጀርን ፈቃድ ጠየቁ። ሰው ስትፈልግ የነበረችው እናት አሁን ጎረቤቶችን ልትቀበል ነው።",
    ],
  ),
  (
    paragraph: 2,
    titles: ["While the walls rose", "وإذ ترتفع القواعد", "መሠረቱ ሲነሳ"],
    text: [
      "Listen for the first request in the prayer of Ibrahim and Ismail as they raised the foundations. They asked Allah to accept their work. Then the prayer widened to include generations still to come. Whom could you remember in a prayer while doing an ordinary task today?",
      "تأمل أول دعاء لإبراهيم وإسماعيل وهما يرفعان القواعد. سألا الله القبول، ثم شمل دعاؤهما أجيالًا ستأتي. من تود أن تذكره بدعوة وأنت تعمل اليوم؟",
      "ኢብራሂምና ኢስማዒል መሠረቱን ሲያነሱ መጀመሪያ ምን ለመኑ? አላህ ሥራቸውን እንዲቀበላቸው። ከዚያም ለሚመጡ ትውልዶች ጸለዩ። ዛሬ ሥራዎን ሲሠሩ ማንን በዱዓ ያስታውሳሉ?",
    ],
  ),
  // Chapter 2
  (
    paragraph: 0,
    titles: ["Two seasons on the road", "رحلتان في العام", "ሁለት ወቅቶች በጉዞ"],
    text: [
      "Winter and summer pass in a few words in Surat Quraysh. A household waiting for food would experience those seasons quite differently. Follow the movement of the surah from the road to the House, then to the relief of eating in safety. Who helped bring your last meal home?",
      "يمر الشتاء والصيف في كلمات قليلة من سورة قريش. كيف يمران على بيت ينتظر الطعام؟ تتبع السورة من الرحلة إلى البيت ثم إلى الشبع والأمن. من ساهم في وصول آخر وجبة إليك؟",
      "በሱረቱ ቁረይሽ ክረምትና በጋ በጥቂት ቃላት ያልፋሉ። ምግብ ለሚጠብቅ ቤተሰብ ግን እንዴት ያልፋሉ? ሱራውን ከጉዞ ወደ ቤቱ፣ ከዚያም ወደ ምግብና ደኅንነት ይከተሉ። የዛሬው ምግብዎ እንዲደርስ ማን ረዳ?",
    ],
  ),
  (
    paragraph: 1,
    titles: ["The year with a name", "عام له اسم", "ስም ያለው ዓመት"],
    text: [
      "A memorable event can give a whole year its name. Read Al-Fil and notice what the verses actually tell you. The association with the Prophet’s birth comes from biography. A date printed beside a story can look more precise than the evidence allows.",
      "قد تسمّي حادثة بارزة عامًا كاملًا. اقرأ سورة الفيل وتأمل ما تذكره الآيات. أما صلة العام بمولد النبي ﷺ فمن كتب السيرة. قد يبدو التاريخ المطبوع أدق مما تسمح به الأدلة.",
      "ታላቅ ክስተት ለአንድ ዓመት ስም ሊሰጥ ይችላል። ሱረቱል ፊልን አንብበው አንቀጾቹ ምን እንደሚናገሩ ያስተውሉ። ዓመቱን ከነቢዩ ﷺ ልደት ጋር የሚያገናኙት የሲራ መጻሕፍት ናቸው። የታተመ ቀን ከማስረጃው በላይ እርግጠኛ ሊመስል ይችላል።",
    ],
  ),
  // Chapter 3
  (
    paragraph: 1,
    titles: ["A change of hands", "من كفالة إلى كفالة", "ከአንድ አሳዳጊ ወደ ሌላ"],
    text: [
      "Read the names slowly. Aminah was his mother. Abd al-Muttalib was his grandfather. Abu Talib was his uncle. In the biography, the passage from one name to the next marks a bereavement and a relative taking responsibility for a child.",
      "اقرأ الأسماء بتأنّ. آمنة أمه، وعبد المطلب جده، وأبو طالب عمه. في السيرة يدل انتقال الكفالة من واحد إلى آخر على فقد عزيز وعلى قريب يتولى رعاية طفل.",
      "ስሞቹን ቀስ ብለው ያንብቡ። አሚና እናታቸው፣ ዐብዱልሙጠሊብ አያታቸው፣ አቡ ጧሊብ አጎታቸው ነበሩ። በሲራው ከአንዱ ስም ወደ ሌላው ማለፍ የወዳጅን ሞትና የሕፃንን ኃላፊነት የተቀበለ ዘመድን ያሳያል።",
    ],
  ),
  (
    paragraph: 2,
    titles: ["A memory becomes a duty", "من الذكرى إلى العمل", "ትውስታ ወደ ኃላፊነት"],
    text: [
      "Al-Duha first looks back at the care Allah gave His Messenger. The verses then turn towards an orphan and a person asking for help. Think of a time someone protected your dignity. What did they say that you could say to someone else?",
      "تذكّر سورة الضحى الرسول ﷺ برعاية الله له، ثم تلفت نظره إلى اليتيم والسائل. تذكّر شخصًا حفظ كرامتك. أي كلمة منه يمكنك أن تقولها لغيرك؟",
      "ሱረቱ ዱሓ አላህ ለመልእክተኛው ያደረገውን እንክብካቤ ታስታውሳለች። ከዚያም ወደ የቲምና ወደ ለማኝ ትመልሰናለች። ክብርዎን የጠበቀልዎን ሰው ያስታውሱ። ለሌላ ሰው ሊደግሙት የሚችሉት የትኛውን ቃል ነው?",
    ],
  ),
  // Chapter 4
  (
    paragraph: 0,
    titles: ["A question about sheep", "سؤال عن الغنم", "ስለ በጎች የቀረበ ጥያቄ"],
    text: [
      "A conversation about earlier prophets turned into a question about the man sitting with the companions. Had he tended sheep too? His answer reaches back to Makkah and the small wage he earned there. A simple follow-up question preserved a detail of his working life.",
      "صار الحديث عن الأنبياء السابقين سؤالًا عمن بين الصحابة. وهل رعى هو الغنم أيضًا؟ أعادهم جوابه إلى مكة والأجر القليل الذي كسبه فيها. حفظ سؤال قصير خبرًا من حياته العملية.",
      "ስለ ቀድሞ ነቢያት የጀመረው ንግግር በሶሐቦች መካከል ስላሉት ነቢይ ጥያቄ ሆነ። እርሳቸውም በግ ጠብቀው ነበር? መልሳቸው ወደ መካና ወደ ትንሹ ክፍያ ይመልሰናል። አጭር ጥያቄ የሥራ ሕይወታቸውን ለእኛ አቆየ።",
    ],
  ),
  (
    paragraph: 1,
    titles: ["Gifts that kept arriving", "هدايا لم تنقطع", "ያልተቋረጡ ስጦታዎች"],
    text: [
      "Years after Khadijah died, her friends still received gifts from the Prophet ﷺ. Aishah remembered that habit. A marriage is often marked by the day it began. Here we learn something about it from the people he continued to remember after it ended.",
      "بعد وفاة خديجة بسنوات ظل النبي ﷺ يهدي إلى صديقاتها. حفظت عائشة هذه العادة. من صلة من أحبتهن خديجة بعد رحيلها نتعلم شيئًا عن وفائه لها.",
      "ኸዲጃ ካረፉ ከዓመታት በኋላም ወዳጆቻቸው ከነቢዩ ﷺ ስጦታ ያገኙ ነበር። ዓኢሻ ይህን ልማድ አስታውሰዋል። ከኸዲጃ ሞት በኋላ ነቢዩ ያልረሷቸው ሰዎች ስለ ትዳራቸው ብዙ ይነግሩናል።",
    ],
  ),
  // Chapter 5
  (
    paragraph: 1,
    titles: ["A voice and a pen", "صوت وقلم", "ድምፅና ብዕር"],
    text: [
      "In Aishah’s account an angel speaks and the Prophet ﷺ listens. Open Al-Alaq and a second way of learning appears beside the spoken word. Allah teaches by the pen. What have you heard that you want to remember well enough to write down?",
      "في رواية عائشة يتكلم المَلَك ويستمع النبي ﷺ. وفي سورة العلق وسيلة أخرى للعلم، فقد علّم الله بالقلم. ما الذي سمعته وتريد أن تقيّده لئلا تنساه؟",
      "በዓኢሻ ዘገባ መልአኩ ይናገራል፣ ነቢዩ ﷺ ያዳምጣሉ። ሱረቱል ዐለቅ ሌላ የዕውቀት መንገድ ታሳየናለች። አላህ በብዕር አስተምሯል። ከሰሙት ላለመርሳት ምን ይጽፋሉ?",
    ],
  ),
  (
    paragraph: 2,
    titles: [
      "Before they went to Waraqah",
      "قبل أن يذهبا إلى ورقة",
      "ወደ ወረቃ ከመሄዳቸው በፊት",
    ],
    text: [
      "Put the two conversations in order. Waraqah could draw on his knowledge of earlier revelation. Khadijah had already offered comfort from another kind of knowledge. She knew how her husband treated guests and relatives. Whose quiet goodness have you seen up close?",
      "رتّب الحديثين. عرف ورقة خبر الوحي السابق. وقبل أن يذهبا إليه طمأنته خديجة بما عرفته من معاملته للضيف والقريب. من رأيت إحسانه عن قرب؟",
      "ወረቃ ስለ ቀድሞው ወሕይ ያውቁ ነበር። ከዚያ በፊት ኸዲጃ ባለቤታቸው እንግዳና ዘመድን እንዴት እንደሚያከብሩ በማስታወስ አረጋጓቸው። የማንን በጎነት በቅርብ አይተዋል?",
    ],
  ),
  // Chapter 6
  (
    paragraph: 0,
    titles: ["Wrapped up again", "التدثّر مرة أخرى", "እንደገና መሸፈን"],
    text: [
      "One request links two reports. Aishah describes the return from Hira. Jabir describes what happened after revelation paused. On both occasions the Prophet ﷺ asked to be covered. The second account carries us straight from that familiar moment to the call to rise.",
      "يجمع بين خبرين طلب واحد. تروي عائشة الرجوع من حراء ويروي جابر ما بعد فترة الوحي. وفي المرتين طلب النبي ﷺ أن يغطّوه، ثم نسمع في الثانية الأمر بالقيام.",
      "ዓኢሻ ከሒራ መመለሳቸውን፣ ጃቢር ደግሞ ወሕይ ከቆየ በኋላ የሆነውን ይተርካሉ። በሁለቱም አጋጣሚ ነቢዩ ﷺ እንዲሸፍኗቸው ጠየቁ። በሁለተኛው እንዲነሡ ታዘዙ።",
    ],
  ),
  (
    paragraph: 2,
    titles: ["A pace for the night", "ترتيل الليل", "የሌሊት ንባብ"],
    text: [
      "Read the opening of Al-Muzzammil slowly. Its address moves from a person wrapped in a garment to a night spent standing, then to the demands of the day. Which part of your day could hold a few unhurried verses?",
      "اقرأ مطلع المزمل بتمهّل. ينتقل الخطاب من المزمل إلى قيام الليل ثم إلى شغل النهار. متى تجد وقتًا لآيات تقرؤها بلا عجلة؟",
      "የሱረቱል ሙዘሚልን መክፈቻ ቀስ ብለው ያንብቡ። ከተከናነቡት ነቢይ ወደ ሌሊት ሶላትና የቀን ሥራ ይወስደናል። ያለ ችኮላ ለንባብ መቼ ጊዜ ያገኛሉ?",
    ],
  ),
  // Chapter 7
  (
    paragraph: 0,
    titles: ["The people who knew him", "الذين عرفوه", "የሚያውቋቸው ሰዎች"],
    text: [
      "Before the warning came a question about trust. The families gathered at Safa could answer it from experience. They had known his speech to be truthful. As you read their reply, remember how many ordinary conversations build a reputation.",
      "سبق الإنذار سؤال عن الثقة. استطاعت الأسر المجتمعة عند الصفا أن تجيب مما عرفت من صدقه. كم حديثًا عاديًا يصنع سمعة الصدق؟",
      "ከማስጠንቀቂያው በፊት ስለ እምነት ጥያቄ ቀረበ። በሶፋ የተሰበሰቡት ቤተሰቦች እውነተኝነታቸውን ያውቁ ነበር። ሰው የሚታመነው በስንት የዕለት ውይይቶች ይሆን?",
    ],
  ),
  (
    paragraph: 2,
    titles: ["A gentler voice", "رفق بالمؤمنين", "ርኅራኄ ለአማኞች"],
    text: [
      "Keep reading after the command to warn close relatives. The very next verse directs the Prophet ﷺ to be gentle with believers who follow him. Imagine how you could give someone a needed reminder while protecting their dignity.",
      "تابع القراءة بعد الأمر بإنذار العشيرة. في الآية التالية أمر بخفض الجناح للمؤمنين. كيف تنصح شخصًا وتحفظ كرامته؟",
      "ዘመዶችን የማስጠንቀቅ ትእዛዝ የሚከተለው አንቀጽ ለአማኞች ርኅሩኅ መሆንን ያዛል። የሰውን ክብር ጠብቀው እንዴት ይመክራሉ?",
    ],
  ),
  // Chapter 8
  (
    paragraph: 1,
    titles: ["A traveller’s safety", "أمن المسافر", "የተጓዥ ደኅንነት"],
    text: [
      "Khabbab and his companions asked for relief. In the answer, safety takes a form anyone could recognize. A traveller could cross a great distance without fearing other people. What ordinary journeys were beyond the reach of those suffering in Makkah?",
      "طلب خبّاب وأصحابه الفرج. وصوّر الجواب الأمن في مسافر يقطع طريقًا طويلًا لا يخشى الناس. أي الرحلات العادية كانت بعيدة عن متناول المضطهدين بمكة؟",
      "ኸባብና ጓደኞቻቸው እፎይታን ፈለጉ። መልሱ ደኅንነትን ሰው ሳይፈራ ረጅም መንገድ በሚጓዝ ሰው ያሳያል። ለተሰደዱት ምን ዓይነት ተራ ጉዞ አዳጋች ነበር?",
    ],
  ),
  (
    paragraph: 2,
    titles: [
      "Who could stand beside Bilal?",
      "من يقف مع بلال؟",
      "ከቢላል ጎን ማን ቆመ?",
    ],
    text: [
      "The biography remembers both Bilal’s endurance and Abu Bakr’s part in securing his freedom. Read the account from the position of a bystander. When someone else is under pressure, which part of the burden could you safely help lift?",
      "تذكر السيرة صبر بلال ودور أبي بكر في عتقه. اقرأ الخبر بعين شاهد. ماذا تستطيع أن تخفف بأمان عن شخص يتعرض للضغط؟",
      "ሲራው የቢላልን ትዕግሥትና አቡበክር ነጻ እንዲወጡ ያደረጉትን ይዘክራል። ተመልካች ቢሆኑ የተጨነቀ ሰውን ሸክም በደኅና እንዴት ያቀሉ ነበር?",
    ],
  ),
  // Chapter 9
  (
    paragraph: 1,
    titles: ["A ship from Yemen", "سفينة من اليمن", "ከየመን የተነሣች መርከብ"],
    text: [
      "Abu Musa heard of the migration while in Yemen. He and his brothers set out to join the Prophet ﷺ. Their ship brought them to Abyssinia, where they found Jaʿfar. Two journeys that had begun in different lands now shared a destination.",
      "بلغ أبا موسى خبر الهجرة في اليمن فخرج مع أخويه إلى النبي ﷺ. حملتهم السفينة إلى الحبشة، فلقوا جعفرًا. التقى طريقان مختلفان على مقصد واحد.",
      "አቡ ሙሳ የሂጅራውን ዜና በየመን ሰምተው ከወንድሞቻቸው ጋር ወደ ነቢዩ ﷺ ተነሡ። መርከቧ ወደ ሐበሻ አደረሰቻቸው። ጃዕፈርን እዚያ አገኙ። ሁለት ጉዞዎች አንድ መድረሻ አገኙ።",
    ],
  ),
  (
    paragraph: 2,
    titles: ["News across the sea", "خبر عبر البحر", "ባሕር ያቋረጠ ዜና"],
    text: [
      "The account of the Negus moves from shelter to bereavement. Those in Madinah could not stand beside his grave. They could gather behind the Prophet ﷺ in prayer. Think of someone far away whose kindness you remember.",
      "تنتقل قصة النجاشي من الإيواء إلى الفقد. لم يكن أهل المدينة عند قبره، لكنهم اجتمعوا خلف النبي ﷺ للصلاة عليه. من البعيد الذي لا تنسى إحسانه؟",
      "የነጃሺ ታሪክ ከመጠለያ ወደ ሐዘን ያልፋል። የመዲና ሰዎች ከመቃብራቸው አጠገብ ባይሆኑም ከነቢዩ ﷺ ኋላ ለሶላት ተሰበሰቡ። የሩቅ ሰውን ውለታ ያስታውሱ።",
    ],
  ),
  // Chapter 10
  (
    paragraph: 0,
    titles: ["What a boycott reaches", "أثر المقاطعة", "የማግለሉ ተፅዕኖ"],
    text: [
      "The pact concerned trade and marriage. Consider how often a household depends on its neighbours for food, work or a family celebration. The terms of the boycott reached into the ordinary decisions that tie families together.",
      "تعلّقت الصحيفة بالبيع والزواج. فكّر في حاجة الأسرة إلى جيرانها للطعام والعمل والفرح. وصلت المقاطعة إلى تفاصيل تربط البيوت ببعضها.",
      "የማግለሉ ስምምነት ንግድንና ጋብቻን ይመለከታል። ቤተሰብ ለምግብ፣ ለሥራና ለደስታ ጎረቤትን ምን ያህል ይፈልጋል? ማግለሉ ቤተሰቦችን የሚያስተሳስሩ ጉዳዮችን ነካ።",
    ],
  ),
  (
    paragraph: 2,
    titles: ["At the door", "عند الباب", "በደጁ ላይ"],
    text: [
      "A familiar way of asking to enter could bring Khadijah to mind long after her death. Grief sometimes returns through a sound. What small habit of someone you miss would you like another generation to know about?",
      "ذكّر صوت الاستئذان النبي ﷺ بخديجة بعد رحيلها. قد تعود الذكرى مع صوت. أي عادة صغيرة لمن تفتقده تحب أن تبقى في ذاكرة الجيل القادم؟",
      "በሩ ላይ የተሰማ የተለመደ ድምፅ ኸዲጃን አስታወሳቸው። ትውስታ በድምፅ ሊመለስ ይችላል። ከሚናፍቁት ሰው ትንሽ ልማድ ለቀጣዩ ትውልድ ምን ይነግራሉ?",
    ],
  ),
  // Chapter 11
  (
    paragraph: 0,
    titles: ["Aishah asks a question", "سؤال عائشة", "የዓኢሻ ጥያቄ"],
    text: [
      "Aishah began with Uhud, a day whose sorrow was well known. Her question made room for the Prophet ﷺ to name a different experience. Sometimes the hardest part of another person’s story is the part we would never have guessed.",
      "بدأت عائشة بأُحد، وهو يوم عُرف حزنه. فتح سؤالها للنبي ﷺ مجالًا ليحدّثها عن يوم آخر. قد نجهل أشد ما مرّ به غيرنا.",
      "ዓኢሻ በኡሑድ ሐዘን ጀመሩ። ጥያቄያቸው ነቢዩ ﷺ ስለ ሌላ ቀን እንዲናገሩ አደረገ። በሰው ታሪክ ከባዱ ክፍል ያልገመትነው ሊሆን ይችላል።",
    ],
  ),
  (
    paragraph: 2,
    titles: ["A generation still to come", "جيل لم يولد بعد", "ገና የሚመጣ ትውልድ"],
    text: [
      "The question was about one painful day. The answer reached into the future, to children and grandchildren who might worship Allah alone. Listen for the shift in time. What becomes possible when you leave room for someone’s circumstances to change?",
      "كان السؤال عن يوم أليم، وامتد الجواب إلى ذرية يُرجى أن تعبد الله وحده. ماذا يتغير حين تترك مجالًا لتبدل أحوال الناس؟",
      "ጥያቄው ስለ አንድ አሳዛኝ ቀን ነበር። መልሱ አላህን ብቻ ወደሚያመልኩ ትውልዶች ተሻገረ። የሰው ሁኔታ ሊለወጥ እንደሚችል ሲያስቡ ምን ይለወጣል?",
    ],
  ),
  // Chapter 12
  (
    paragraph: 0,
    titles: ["Two sanctuaries", "مسجدان", "ሁለት መስጊዶች"],
    text: [
      "The opening of Al-Isra names the two mosques and describes the surroundings of the farther one as blessed. Pause at the purpose of the journey given in the verse. Then turn to the reports for the account of the ascent.",
      "يسمّي مطلع الإسراء المسجدين ويذكر بركة ما حول الأقصى. قف عند غاية الرحلة في الآية، ثم ارجع إلى الأحاديث لخبر المعراج.",
      "የአልኢስራእ መክፈቻ ሁለቱን መስጊዶችና በአቅሳ ዙሪያ ያለውን በረከት ይጠቅሳል። የጉዞውን ዓላማ ያስተውሉ። ከዚያም ስለ ሚዕራጅ ሐዲሶቹን ያንብቡ።",
    ],
  ),
  (
    paragraph: 1,
    titles: ["Musa’s counsel", "مشورة موسى", "የሙሳ ምክር"],
    text: [
      "Musa’s advice returned again and again to the capacity of the community. Each time, the Prophet ﷺ sought greater ease for his people. When you hear the next call to prayer, remember that concern for the people who would answer it.",
      "عاد موسى في مشورته إلى طاقة الأمة، وسأل النبي ﷺ التخفيف لها مرارًا. تذكّر هذه العناية بمن سيجيب النداء حين تسمع الأذان.",
      "ሙሳ የሕዝቡን አቅም ደጋግመው አስታወሱ። ነቢዩ ﷺ ለሕዝባቸው እንዲቀልላቸው ለመኑ። የሚቀጥለውን አዛን ሲሰሙ ይህን እንክብካቤ ያስታውሱ።",
    ],
  ),
  // Chapter 13
  (
    paragraph: 1,
    titles: ["Before the arrival", "قبل الوصول", "ከመድረሳቸው በፊት"],
    text: [
      "Ask who came to Yathrib first, and a teacher enters the story. Musʿab ibn Umayr taught people to recite the Quran. By the time the Prophet ﷺ arrived, some of those welcoming him had already learned words he had brought.",
      "من سبق إلى يثرب؟ يبرز هنا معلّم، هو مصعب بن عمير. أقرأ الناس القرآن، فتعلّم بعض من استقبلوا النبي ﷺ مما جاء به قبل أن يروه.",
      "ወደ የሥሪብ ማን ቀደመ? ሙስዐብ ኢብን ዑመይር ቁርአንን አስተማሩ። ነቢዩን ﷺ ከተቀበሉት አንዳንዶች ሳያዩዋቸው ያመጡትን ቃል ተምረው ነበር።",
    ],
  ),
  (
    paragraph: 0,
    titles: ["A name earned by helping", "اسم من النصرة", "ከእርዳታ የተገኘ ስም"],
    text: [
      "Aws and Khazraj were names people brought with them to Aqabah. Ansar is the name by which generations remember their help. What would offering protection to strangers ask of a whole household?",
      "الأوس والخزرج اسمان حملهما أهل يثرب إلى العقبة. وباسم الأنصار بقي أثر نصرتهم. ماذا يتطلب إيواء الغرباء من أسرة كاملة؟",
      "አውስና ኸዝረጅ ወደ ዐቀባ የመጡባቸው ስሞች ናቸው። ትውልዶች በአንሷር ስም እርዳታቸውን ያስታውሳሉ። ስደተኛን ማስጠለል ከቤተሰብ ምን ይጠይቃል?",
    ],
  ),
  // Chapter 14
  (
    paragraph: 0,
    titles: ["A strip of cloth", "قطعة من نطاق", "የመታጠቂያ ቁራጭ"],
    text: [
      "A journey remembered across centuries needed someone to close a food bag. Asma used part of her waistband. Her actions earned her a name, Dhat al-Nitaqayn, the woman of the two waistbands. A small household detail carries her story into our own time.",
      "احتاج سفر بقي ذكره قرونًا إلى من يربط سفرة الطعام. شقّت أسماء من نطاقها، وعُرفت بذات النطاقين. حفظ تفصيل من البيت ذكرها إلى اليوم.",
      "ለዘመናት በሚታወሰው ጉዞ የምግብ ከረጢት ማሰር አስፈለገ። አስማእ ከመታጠቂያቸው ቆርጠው አሰሩ። ባለ ሁለት መታጠቂያ ተብለው ታወቁ።",
    ],
  ),
  (
    paragraph: 1,
    titles: [
      "Three nights, many hands",
      "ثلاث ليالٍ وأيدٍ كثيرة",
      "ሦስት ሌሊቶችና ብዙ እጆች",
    ],
    text: [
      "Set the three nights beside the names. Abdullah carried news. Amir brought the flock. A guide was entrusted with the mounts and kept the appointment. Which part of a shared task can others count on you to remember?",
      "اربط الليالي الثلاث بالأسماء. جاء عبد الله بالأخبار، وعامر بالغنم، وحفظ الدليل الراحلتين ووفى بالموعد. أي جزء من عمل مشترك يطمئن الناس إلى أنك ستتولاه؟",
      "ዐብዱላህ ዜና፣ ዓሚር መንጋውን አመጡ። መንገድ መሪው ግመሎቹን ጠብቆ ቀጠሮውን አከበረ። በጋራ ሥራ ውስጥ ሰዎች ለየትኛው ድርሻ ይተማመኑብዎታል?",
    ],
  ),
  // Chapter 15
  (
    paragraph: 1,
    titles: [
      "Where dates once dried",
      "موضع تجفيف التمر",
      "ቴምር ይደርቅበት የነበረ ቦታ",
    ],
    text: [
      "Before it was a place of prayer, it was a space where dates dried. The reports remember who owned it and who carried material to build there. When you enter a mosque, how often do you think of the people who made room for you?",
      "كان موضع المسجد مربدًا للتمر. تذكر الروايات أصحابه ومن حمل مواد البناء. حين تدخل مسجدًا، هل تذكر من هيأ لك المكان؟",
      "መስጊዱ የተሠራበት ቦታ ቴምር ይደርቅበት ነበር። ዘገባው ባለቤቶቹንና ለግንባታው የተሸከሙትን ይጠቅሳል። መስጊድ ሲገቡ ቦታውን ያዘጋጁትን ያስባሉ?",
    ],
  ),
  (
    paragraph: 2,
    titles: ["Missing Makkah", "الشوق إلى مكة", "የመካ ናፍቆት"],
    text: [
      "The welcome in Madinah was real. So was the longing for Makkah. Aishah remembered the fever that struck Abu Bakr and Bilal. The Prophet ﷺ prayed for love of their new city. A person can be grateful for a welcome and still miss home.",
      "فرحوا بالترحيب واشتاقوا إلى مكة. روت عائشة حمى أبي بكر وبلال، ودعا النبي ﷺ بحب المدينة. قد يشكر المرء مضيفه ويشتاق إلى داره معًا.",
      "የመዲና አቀባበልም የመካ ናፍቆትም እውን ነበሩ። ዓኢሻ የአቡበክርንና የቢላልን ትኩሳት ተረኩ። ነቢዩ ﷺ መዲናን እንዲወዱ ጸለዩ። አመስጋኝ ሰውም አገሩን ይናፍቃል።",
    ],
  ),
  // Chapter 16
  (
    paragraph: 0,
    titles: ["Directions were enough", "دلّني على السوق", "የገበያውን መንገድ"],
    text: [
      "Saʿd was ready to share what he owned. Abd al-Rahman asked for something Saʿd could give without spending anything. He knew the city. A few directions would let the newcomer put his own experience to work. What do you know about your neighbourhood that might help someone new?",
      "عرض سعد ماله، وطلب عبد الرحمن ما لا يكلّف سعدًا شيئًا. كان يعرف المدينة ودلالة السوق تتيح للوافد أن يعمل بخبرته. ماذا تعرف عن حيّك مما ينفع وافدًا؟",
      "ሰዕድ ንብረታቸውን ሊያካፍሉ ፈቀዱ። ዐብዱረሕማን ግን ከተማዋን የሚያውቁትን ሰዕድ የገበያውን መንገድ ጠየቁ። ለአዲስ መጪ የሚጠቅም ስለ ሰፈርዎ ምን ያውቃሉ?",
    ],
  ),
  (
    paragraph: 2,
    titles: ["Beyond one household", "أبعد من بيت واحد", "ከአንድ ቤት ባሻገር"],
    text: [
      "Move from the two men at the market to the agreements described in the biography. What happens when neighbours disagree? Among the questions facing Madinah was how groups with different commitments could share responsibility for their city.",
      "انتقل من الرجلين إلى ما ترويه السيرة عن الصحيفة. ماذا يحدث عند اختلاف الجيران؟ كيف تشترك جماعات مختلفة في مسؤولية المدينة؟",
      "ከሁለቱ ሰዎች ወደ ሲራው ወደሚተርከው ስምምነት ይሂዱ። ጎረቤቶች ሲለያዩስ? የተለያዩ ማኅበረሰቦች የከተማቸውን ኃላፊነት እንዴት ይጋራሉ?",
    ],
  ),
  // Chapter 17
  (
    paragraph: 0,
    titles: ["In the middle of prayer", "في أثناء الصلاة", "በሶላት መካከል"],
    text: [
      "A man finished praying in the new direction and passed people still facing the previous one. He told them what he had just witnessed. The news reached them between the beginning and end of a single prayer. They turned together.",
      "صلّى رجل إلى القبلة الجديدة ومر بقوم يصلّون إلى السابقة. أخبرهم بما شهد، فبلغهم الخبر في أثناء صلاتهم واستداروا معًا.",
      "አንድ ሰው ወደ አዲሱ ቂብላ ሰግዶ ወደ ቀድሞው እየሰገዱ ባሉ ሰዎች አለፈ። ያየውን ነገራቸው። በሶላታቸው መካከል አብረው ዞሩ።",
    ],
  ),
  (
    paragraph: 1,
    titles: ["What of earlier prayers?", "والصلاة الماضية؟", "ቀድሞ የተሰገደውስ?"],
    text: [
      "A change for the living raised a question about those who had died. What of their prayers towards Jerusalem? Read verse 143 of Al-Baqarah with those absent members of the community in mind. Notice the reassurance that their faith would never be lost.",
      "أثار التحول سؤالًا عمن ماتوا. ماذا عن صلاتهم إلى بيت المقدس؟ اقرأ البقرة ١٤٣ مستحضرًا أولئك الغائبين وتأمل الطمأنينة بأن الله لا يضيع إيمانهم.",
      "ለሕያዋን የመጣው ለውጥ ስለ ሞቱት ጥያቄ አስነሣ። ወደ ቁድስ የሰገዱትስ? እነርሱን እያሰቡ አልበቀራ 143ን ያንብቡ። አላህ እምነታቸውን አያጠፋም።",
    ],
  ),
  // Chapter 18
  (
    paragraph: 1,
    titles: ["Standing close", "بقربه", "በአጠገባቸው"],
    text: [
      "Umar’s account lets us see two people in a moment of need. The Prophet ﷺ was absorbed in supplication. Abu Bakr was near enough to notice and offer reassurance. What does it take to notice when a person others depend on needs support?",
      "يرينا خبر عمر النبي ﷺ مستغرقًا في الدعاء وأبا بكر قريبًا منه يطمئنه. كيف ننتبه لحاجة من يعتمد الناس عليه إلى المساندة؟",
      "የዑመር ዘገባ ነቢዩ ﷺ በዱዓ ሲጠመዱ አቡበክር በአጠገባቸው ሆነው ሲያጽናኗቸው ያሳያል። ሌሎች የሚተማመኑበት ሰው እርዳታ ሲፈልግ እንዴት እናስተውላለን?",
    ],
  ),
  (
    paragraph: 2,
    titles: ["After the relief", "بعد الفرج", "ከእፎይታ በኋላ"],
    text: [
      "The first verse of Al-Anfal opens with a question about possessions. Among the first instructions in the answer is to mend relations. Think of the last time a shared success led to an argument about credit. What could have repaired it?",
      "يبدأ الأنفال بسؤال عن الغنائم، ومن أول ما جاء في الجواب إصلاح ذات البين. هل أعقب نجاحًا مشتركًا خلاف على الفضل؟ ما الذي كان يصلحه؟",
      "አልአንፋል ስለ ምርኮ በጥያቄ ይጀምራል። ከመጀመሪያዎቹ መልሶች አንዱ ግንኙነትን ማስተካከል ነው። ከጋራ ስኬት በኋላ የሚነሣን ክርክር እንዴት ያስታርቃሉ?",
    ],
  ),
  // Chapter 19
  (
    paragraph: 1,
    titles: ["A question heard twice", "سؤال يتردد صداه", "ሁለቴ የተሰማ ጥያቄ"],
    text: [
      "Read Al Imran 144 here, after Uhud. Keep its question in mind until the day Abu Bakr will stand before a grieving community in Madinah. The same words will meet the listeners in two different moments of loss.",
      "اقرأ آل عمران ١٤٤ هنا بعد أُحد. احفظ سؤالها حتى يقف أبو بكر أمام أهل المدينة عند وفاة النبي ﷺ. ستبلغ الكلمات نفسها السامعين في لحظتين مختلفتين.",
      "ከኡሑድ በኋላ አሊ ዒምራን 144ን ያንብቡ። አቡበክር በመዲና በሐዘንተኞች ፊት እስኪቆሙ ጥያቄውን ያስታውሱ። ቃላቱ በሁለት የሐዘን ጊዜያት ይሰማሉ።",
    ],
  ),
  (
    paragraph: 2,
    titles: ["A seat in the discussion", "موضع في الشورى", "በምክክር ውስጥ ቦታ"],
    text: [
      "Pardon them. Seek forgiveness for them. Consult them. Follow the sequence of ideas in Al Imran 159. What would it mean to ask for a person’s judgment again after a mistake you both remember?",
      "تأمل ترتيب المعاني في آل عمران ١٥٩، العفو ثم الاستغفار ثم المشاورة. كيف تطلب رأي إنسان بعد خطأ لا يزال كلاكما يذكره؟",
      "በአሊ ዒምራን 159 የሐሳቦቹን ቅደም ተከተል ያስተውሉ። ይቅር ማለት፣ ምሕረት መለመን፣ ማማከር። ከስህተት በኋላ እንደገና ምክር መጠየቅ ምን ማለት ነው?",
    ],
  ),
  // Chapter 20
  (
    paragraph: 0,
    titles: ["How Anas remembered them", "كيف ذكرهم أنس", "አነስ እንዴት አስታወሷቸው?"],
    text: [
      "When Anas spoke of the reciters, he remembered a rhythm of service. Their nights were given to worship and their days included work for people in need. To remember the people who died, start with how they lived.",
      "ذكر أنس من حياة القراء عبادة الليل والعمل نهارًا لأهل الحاجة. قبل أن تقرأ خبر موتهم، تذكّر كيف عاشوا.",
      "አነስ ስለ ቁርአን አንባቢዎቹ ሲናገሩ የሌሊት ኢባዳቸውንና በቀን ለችግረኞች የሠሩትን አስታወሱ። ስለ ሞታቸው ከማንበብ በፊት ሕይወታቸውን ያስቡ።",
    ],
  ),
  (
    paragraph: 2,
    titles: ["Those who came later", "الذين جاؤوا من بعدهم", "ከእነርሱ በኋላ የመጡት"],
    text: [
      "In Al-Hashr, after the emigrants and their hosts, a third group appears. These people come later and pray for those who preceded them in faith. There is a place in this passage for a reader many centuries away.",
      "بعد المهاجرين والأنصار في الحشر يأتي قوم يدعون لمن سبقهم بالإيمان. في هذا الدعاء موضع لقارئ تفصله عنهم قرون.",
      "በሱረቱል ሐሽር ከስደተኞቹና ከተቀባዮቹ በኋላ በእምነት ለቀደሟቸው የሚጸልዩ ሰዎች ይጠቀሳሉ። በዚህ ዱዓ ለዛሬው አንባቢም ቦታ አለ።",
    ],
  ),
  // Chapter 21
  (
    paragraph: 0,
    titles: ["Hunger remembered", "ذاكرة الجوع", "የረሃብ ትውስታ"],
    text: [
      "The story of the Trench is also a story about food. The reports remember people doing exhausting work while hungry and the Prophet ﷺ working beside them. Which ordinary need is easiest to miss when a community is worried about something much bigger?",
      "من أخبار الخندق ما يذكّر بجوع العاملين ومشاركة النبي ﷺ لهم في العمل. ما الحاجة اليومية التي قد ننساها عند انشغالنا بأمر كبير؟",
      "የኸንደቅ ታሪክ ሰዎች ተርበው እንደሠሩና ነቢዩ ﷺ ከእነርሱ ጋር እንደነበሩ ያስታውሳል። በትልቅ ጭንቀት የትኛውን የዕለት ፍላጎት እንረሳለን?",
    ],
  ),
  (
    paragraph: 1,
    titles: ["Promises under pressure", "العهد وقت الشدة", "በችግር ጊዜ የተጠበቀ ቃል"],
    text: [
      "Look for the language of promises in Al-Ahzab. The same danger faced the city, yet people spoke about their commitments in very different ways. Which promises would be easier to keep if we were honest about our limits before making them?",
      "تتبّع ذكر العهود في الأحزاب. واجهت المدينة خطرًا واحدًا واختلف حديث الناس عن التزاماتهم. أي وعود يسهل الوفاء بها إذا عرفنا طاقتنا أولًا؟",
      "በአልአሕዛብ ስለ ቃል ኪዳን የተጠቀሰውን ይከተሉ። አደጋው አንድ ነበር፣ ሰዎች ግን ስለ ቃላቸው በተለያየ መንገድ ተናገሩ። አቅማችንን ካወቅን የትኛውን ቃል ማክበር ይቀለናል?",
    ],
  ),
  // Chapter 22
  (
    paragraph: 0,
    titles: ["The last person to know", "آخر من علم", "በመጨረሻ የሰሙት"],
    text: [
      "Aishah’s account lets the reader know something that she herself did not yet know during her illness. Other people were talking about her. Pause there. How different a story sounds when we hear it from the person whose name others have been passing around.",
      "تخبرنا عائشة بما لم تكن تعلمه أيام مرضها، فقد كان الناس يتحدثون عنها. كيف يتغير وقع القصة حين نسمعها ممن تناقل الناس اسمه؟",
      "ዓኢሻ ታመው ሳሉ ያላወቁትን ይነግሩናል። ሰዎች ስለ እርሳቸው ያወሩ ነበር። ከተወራበት ሰው ስንሰማ ታሪኩ እንዴት ይለወጣል?",
    ],
  ),
  (
    paragraph: 2,
    titles: ["The gift resumed", "عطاء عاد", "እንደገና የቀጠለ እርዳታ"],
    text: [
      "A verse about forgiveness reached a very particular household. Abu Bakr had supported a relative who helped spread the accusation against his daughter. He resumed that assistance. Return to Al-Nur 22 and look for the question about our own need for forgiveness.",
      "بلغت آية العفو بيت أبي بكر. فعاد إلى النفقة على قريب شارك في الإفك على ابنته. ارجع إلى النور ٢٢ وتأمل السؤال عن حاجتنا إلى مغفرة الله.",
      "የይቅርታ አንቀጽ ወደ አቡበክር ቤት ደረሰ። ስለ ልጃቸው ሐሰት ለተናገረ ዘመድ እርዳታውን ቀጠሉ። በአንኑር 22 ስለ ራሳችን ይቅርታ የቀረበውን ጥያቄ ያስቡ።",
    ],
  ),
  // Chapter 23
  (
    paragraph: 2,
    titles: ["Umm Salamah’s advice", "رأي أم سلمة", "የኡሙ ሰለማ ምክር"],
    text: [
      "The pilgrims had heard what to do. They were struggling to act on it. Umm Salamah suggested that the Prophet ﷺ go out and begin the rites himself. When the companions saw him, they followed. Think of a task you could begin alongside someone who feels stuck.",
      "سمع الناس الأمر وشق عليهم العمل به. أشارت أم سلمة أن يبدأ النبي ﷺ بنفسه، فلما رأوه اتبعوه. أي عمل يمكنك أن تبدأه مع من يصعب عليه البدء؟",
      "ሐጃጆቹ ትእዛዙን ሰምተው መፈጸም ከበዳቸው። ኡሙ ሰለማ ነቢዩ ﷺ ራሳቸው እንዲጀምሩ መከሩ። ሲያዩዋቸው ተከተሉ። መጀመር ከከበደው ሰው ጋር ምን ይጀምራሉ?",
    ],
  ),
  (
    paragraph: 0,
    titles: ["Beneath the tree", "تحت الشجرة", "ከዛፉ ሥር"],
    text: [
      "The pledge beneath the tree came before the pilgrims knew how the journey would end. Read verse 18 of Al-Fath. Notice what Allah knew about their hearts. Then read verse 27 and look ahead to a visit still to come.",
      "بايعوا تحت الشجرة قبل أن يتبين ختام الرحلة. اقرأ الفتح ١٨ وتأمل ما علمه الله من قلوبهم، ثم انظر في الآية ٢٧ إلى زيارة آتية.",
      "ጉዞው እንዴት እንደሚያልቅ ሳያውቁ ከዛፉ ሥር ቃል ገቡ። አልፈትሕ 18 ላይ አላህ ስለ ልባቸው ያወቀውን፣ በ27 የሚመጣውን ጉብኝት ያስተውሉ።",
    ],
  ),
  // Chapter 24
  (
    paragraph: 1,
    titles: ["An unlikely witness", "شاهد من الخصوم", "ያልተጠበቀ ምስክር"],
    text: [
      "Who could tell Heraclius about Muhammad ﷺ? In the report a man who still opposed him answered questions about his honesty and the people who followed him. Notice what Abu Sufyan could say about the Prophet’s conduct even before accepting his message.",
      "من يجيب هرقل عن محمد ﷺ؟ تولى الجواب أبو سفيان وهو يومئذ من خصومه. تأمل شهادته بخلقه قبل أن يؤمن برسالته.",
      "ለሂረቅል ስለ ሙሐመድ ﷺ ማን ሊነግረው ይችላል? ያኔ ተቃዋሚ የነበሩት አቡ ሱፍያን መለሱ። ከማመናቸው በፊት ስለ ባሕርያቸው የመሰከሩትን ያስተውሉ።",
    ],
  ),
  (
    paragraph: 2,
    titles: ["The visit they had postponed", "الزيارة المؤجلة", "የተላለፈው ጉብኝት"],
    text: [
      "Hold two journeys together. On the first, the pilgrims turned back at Hudaybiyyah. On the second, they entered Makkah for Umrah. Read the promise of safe entry again from the perspective of someone who had made both journeys.",
      "اجمع بين سفرتين. في الأولى رجعوا من الحديبية وفي الثانية دخلوا مكة للعمرة. اقرأ وعد الدخول آمنين بعين من شهد الرحلتين.",
      "ሁለቱን ጉዞዎች ያነጻጽሩ። በመጀመሪያው ከሑደይቢያ ተመለሱ። በሁለተኛው ለዑምራ መካ ገቡ። በሁለቱም ጉዞ እንደነበረ ሰው የሰላም መግቢያውን ተስፋ ያንብቡ።",
    ],
  ),
  // Chapter 25
  (
    paragraph: 0,
    titles: ["A name heard again", "اسم يعود إلى الرواية", "ዳግም የተሰማ ስም"],
    text: [
      "Remember Zayd among the earliest believers and Jaʿfar among the emigrants to Abyssinia. Now Anas recalls the Prophet’s tears as he spoke of their deaths and that of Abdullah ibn Rawahah. A name on a list carries a whole life.",
      "تذكّر زيدًا في السابقين وجعفرًا في مهاجري الحبشة. والآن يصف أنس دمع النبي ﷺ حين نعى الاثنين وعبد الله بن رواحة. وراء كل اسم حياة.",
      "ዘይድን ከቀድሞ አማኞች፣ ጃዕፈርን ከሐበሻ ስደተኞች ጋር ያስታውሱ። አነስ የሁለቱንና የዐብዱላህ ኢብን ረዋሓን ሞት ሲናገሩ የነቢዩን ﷺ እንባ ይተርካሉ። ከስም ጀርባ ሕይወት አለ።",
    ],
  ),
  (
    paragraph: 2,
    titles: ["Back at the House", "العودة إلى البيت", "ወደ ቤቱ መመለስ"],
    text: [
      "The series began with Ibrahim and Ismail praying as they raised the foundations. Ibn Masʿud now recalls words about truth and falsehood spoken at that same House. Go back to the prayer in Al-Baqarah. What did the two builders ask for their descendants?",
      "بدأت الحكاية بدعاء إبراهيم وإسماعيل عند رفع القواعد. وهنا يروي ابن مسعود كلمات عن الحق والباطل عند البيت نفسه. ماذا سأل البانيان لذريتهما في البقرة؟",
      "ታሪኩ ኢብራሂምና ኢስማዒል መሠረቱን ሲያነሱ ባደረጉት ዱዓ ጀመረ። ኢብን መስዑድ በዚያው ቤት ስለ እውነትና ሐሰት የተነበበውን ይተርካሉ። ገንቢዎቹ ለዘራቸው ምን ለመኑ?",
    ],
  ),
  // Chapter 26
  (
    paragraph: 0,
    titles: ["When the earth felt narrow", "حين ضاقت الأرض", "ምድር ስትጠብ"],
    text: [
      "First comes confidence in numbers. Then even the wide earth seems too narrow. Read the next verse of Al-Tawbah and notice who sends calm. When has counting what you have given you a false sense of security?",
      "إعجاب بالكثرة، ثم أرض واسعة تضيق. اقرأ الآية التالية من التوبة وتأمل مَن أنزل السكينة. متى أغرّك الاعتماد على العدد؟",
      "በብዛት መተማመን፣ ከዚያም ሰፊዋ ምድር ጠበበች። ቀጣዩን የአትተውባ አንቀጽ ያንብቡ። መረጋጋትን ማን አወረደ? ቁጥር መቼ አሳስቶዎታል?",
    ],
  ),
  (
    paragraph: 2,
    titles: ["The road back to Madinah", "طريق المدينة", "ወደ መዲና መመለስ"],
    text: [
      "Follow the Ansar through two moments. First they waited to see what would be distributed. Later they heard who would travel home with them. Their tears belong to the second moment. What did the Prophet ﷺ help them see about their relationship?",
      "انتظر الأنصار ما يُقسم، ثم سمعوا من يرجع معهم إلى المدينة. هنا جرت دموعهم. ماذا بيّن لهم النبي ﷺ من مكانتهم عنده؟",
      "አንሷሮች የሚከፈለውን ጠበቁ። ከዚያም ከእነርሱ ጋር ወደ መዲና የሚመለሱትን ሰሙ። ያኔ አለቀሱ። ነቢዩ ﷺ ስለ ቦታቸው ምን አሳዩአቸው?",
    ],
  ),
  // Chapter 27
  (
    paragraph: 0,
    titles: ["One more tomorrow", "غدًا مرة أخرى", "ነገ እንደገና"],
    text: [
      "Kaʿb could remember having everything he needed. Each day he expected to get ready and each evening he had made little progress. The distance between him and the travellers grew while he stayed in the same place. What small preparation can you make now?",
      "كان كعب مستطيعًا. كل يوم يؤمّل أن يتجهز ويمضي اليوم ولم يفعل. ابتعد الركب وهو في مكانه. ما الخطوة الصغيرة التي تستطيعها الآن؟",
      "ከዕብ አቅም ነበራቸው። በየቀኑ ለመዘጋጀት ያስቡ ነበር፣ ቀኑ ግን ያልፍ ነበር። እርሳቸው እዚያው ሳሉ ተጓዦቹ ራቁ። አሁን ምን ትንሽ ዝግጅት ያደርጋሉ?",
    ],
  ),
  (
    paragraph: 2,
    titles: [
      "After the fiftieth night",
      "بعد الليلة الخمسين",
      "ከሃምሳኛው ሌሊት በኋላ",
    ],
    text: [
      "Kaʿb told the story himself. Read about his relief, then look at the verse following the account of the three in Al-Tawbah. A very personal story opens into a call to all believers to keep company with truthful people.",
      "روى كعب قصته بنفسه. اقرأ خبر فرجه ثم الآية التالية لذكر الثلاثة في التوبة. من قصة خاصة إلى نداء للمؤمنين أن يكونوا مع الصادقين.",
      "ከዕብ ታሪካቸውን ራሳቸው ተረኩ። እፎይታቸውን ካነበቡ በኋላ በአትተውባ የሦስቱን ታሪክ የሚከተለውን ይመልከቱ። አማኞች ከእውነተኞች ጋር እንዲሆኑ ተጠሩ።",
    ],
  ),
  // Chapter 28
  (
    paragraph: 0,
    titles: ["A lesson to carry home", "علم يعودون به", "ወደ ቤት የሚወስዱት ትምህርት"],
    text: [
      "Travel was difficult for the visitors from Abd al-Qays. They needed teaching they could carry back to others. Think about the question they brought to Madinah. How would you listen differently if an entire household was waiting for you to teach them?",
      "شق السفر على وفد عبد القيس، فطلبوا علمًا يرجعون به إلى قومهم. كيف تنصت لو كانت أسرة كاملة تنتظر أن تعلّمها؟",
      "ለዐብዱልቀይስ ልዑካን ጉዞው ከባድ ነበር። ለሕዝባቸው የሚወስዱትን ትምህርት ጠየቁ። ቤተሰብዎ እንዲያስተምሩት ቢጠብቅ እንዴት ያዳምጣሉ?",
    ],
  ),
  (
    paragraph: 1,
    titles: ["Outside the rooms", "من وراء الحجرات", "ከክፍሎቹ ውጭ"],
    text: [
      "In Al-Hujurat even the space outside a home becomes a place to learn. Think about the voices calling from outside and the alternative of waiting. When did someone last give you time to answer at your own pace?",
      "في الحجرات نتعلم حتى عند باب البيت. تأمل النداء من الخارج وفضل الانتظار. متى أمهلك أحد لتجيبه في وقت يناسبك؟",
      "በአልሑጁራት ከቤት ውጭም እንማራለን። ከውጭ መጣራትንና መጠበቅን ያስቡ። ለመመለስ ጊዜ የሰጠዎት ማን ነበር?",
    ],
  ),
  // Chapter 29
  (
    paragraph: 0,
    titles: [
      "As far as Jabir could see",
      "على امتداد بصر جابر",
      "ጃቢር እስከሚያዩት ድረስ",
    ],
    text: [
      "In Jabir’s account the road fills with pilgrims on every side. In the middle of so much movement, the companions watched carefully. A gesture or a pause they remembered could become part of what someone far away would learn about the pilgrimage.",
      "في خبر جابر امتد الحجيج في كل جهة. وبين الجموع راقب الصحابة باهتمام. حركة أو وقفة حفظوها صارت علمًا لمن بَعُد عنهم.",
      "በጃቢር ዘገባ መንገዱ በየአቅጣጫው በሐጃጆች ተሞላ። ሶሐቦች በጥንቃቄ ተመለከቱ። ያስታወሱት እንቅስቃሴ ወይም ቆምታ ሩቅ ላለ ሰው ትምህርት ሆነ።",
    ],
  ),
  (
    paragraph: 2,
    titles: ["A listener who was absent", "سامع لم يحضر", "ያልተገኘ አድማጭ"],
    text: [
      "The people present were asked to convey what they had heard to those who were absent. You are one of the people the report has reached. If you passed it on today, which details would you check before speaking?",
      "طُلب ممن شهد أن يبلغ الغائب. وأنت ممن بلغهم الخبر. أي تفاصيل ستراجعها لو نقلته اليوم؟",
      "የተገኙት ላልተገኙት እንዲያደርሱ ተጠየቁ። ዘገባው እርስዎም ዘንድ ደርሷል። ዛሬ ለሌላ ሰው ቢያደርሱ ምን ያረጋግጣሉ?",
    ],
  ),
  // Chapter 30
  (
    paragraph: 1,
    titles: ["What the tears meant", "معنى الدموع", "የእንባው ትርጉም"],
    text: [
      "Abd al-Rahman saw the Prophet ﷺ weeping and asked about it. In the answer a father named what those tears meant. Mercy. How might that answer change the way you sit beside someone who has just lost a loved one?",
      "رأى عبد الرحمن دموع النبي ﷺ فسأله. وسمّى الأب ما وراء الدموع، إنها الرحمة. كيف يؤثر جوابه في جلوسك مع مفجوع؟",
      "ዐብዱረሕማን የነቢዩን ﷺ እንባ አይተው ጠየቁ። አባትየው ትርጉሙን ነገሯቸው። ርኅራኄ። ይህ መልስ ሐዘንተኛ ጎን ሲቀመጡ ምን ይለውጣል?",
    ],
  ),
  (
    paragraph: 2,
    titles: ["When visitors had gone", "بعد انصراف الزوار", "እንግዶች ከሄዱ በኋላ"],
    text: [
      "Someone asked Aishah how the Prophet ﷺ spent his time at home. She described him helping his family until prayer time. Whose daily work in your home goes unnoticed, and what part of it could you share today?",
      "سُئلت عائشة عن عمل النبي ﷺ في بيته فذكرت خدمته لأهله حتى الصلاة. من يعمل في بيتك دون أن يلحظ أحد؟ كيف تشاركه اليوم؟",
      "ዓኢሻ ነቢዩ ﷺ በቤታቸው ምን እንደሚሠሩ ተጠየቁ። ሶላት እስኪደርስ ቤተሰባቸውን ያግዙ ነበር። ዛሬ የማንን የቤት ሥራ ይጋራሉ?",
    ],
  ),
  // Chapter 31
  (
    paragraph: 0,
    titles: ["A view through the curtain", "من وراء الستر", "ከመጋረጃው ጀርባ"],
    text: [
      "Anas remembered the rows of worshippers and the curtain rising. Abu Bakr was leading them. For a moment the congregation could see the Prophet ﷺ looking at them. Stay with that small scene before moving to the news that followed.",
      "حفظ أنس منظر الصفوف وارتفاع الستر وأبو بكر يؤم الناس. رأوا النبي ﷺ ينظر إليهم. تمهّل عند هذا المشهد قبل الانتقال إلى ما تلاه.",
      "አነስ የሰጋጆቹን ሰልፍና መጋረጃው ሲነሣ አስታወሱ። አቡበክር ያሰግዱ ነበር። ነቢዩ ﷺ ሲመለከቷቸው አዩ። ወደሚቀጥለው ዜና ከማለፍዎ በፊት ቆም ይበሉ።",
    ],
  ),
  (
    paragraph: 2,
    titles: ["Words heard anew", "كلمات تُسمع من جديد", "ዳግም የተሰሙ ቃላት"],
    text: [
      "Years earlier the believers had heard a question after Uhud. What would they do if the Messenger died? Now Abu Bakr recited those words in Madinah. Read the same verse again after hearing Aishah’s account of that day.",
      "بعد أُحد سمعوا سؤالًا عما يفعلون إن مات الرسول. والآن تلا أبو بكر الآية في المدينة. اقرأها ثانية بعد سماع خبر عائشة عن ذلك اليوم.",
      "ከኡሑድ በኋላ መልእክተኛው ቢሞቱ ምን እንደሚያደርጉ ተጠይቀው ነበር። አሁን አቡበክር ያን አንቀጽ በመዲና አነበቡ። የዓኢሻን ዘገባ ሰምተው ደግመው ያንብቡ።",
    ],
  ),
  // Chapter 32
  (
    paragraph: 1,
    titles: ["Why Zayd hesitated", "لماذا تردد زيد؟", "ዘይድ ለምን አመነቱ?"],
    text: [
      "Umar saw the danger of losing reciters. Abu Bakr and then Zayd wondered how to begin a task the Prophet ﷺ had never undertaken in that form. Their questions show how seriously they took both the risk of delay and the weight of the work.",
      "خشي عمر ذهاب القراء، وتساءل أبو بكر ثم زيد عن عمل لم يفعله النبي ﷺ بهذه الصورة. تكشف أسئلتهم ثقل الأمانة وخطر التأخير.",
      "ዑመር አንባቢዎቹን ማጣት አሳሰባቸው። አቡበክርና ዘይድ ነቢዩ ﷺ በዚያ መልክ ያልሠሩትን እንዴት እንደሚጀምሩ ጠየቁ። ጥያቄዎቹ የኃላፊነቱን ክብደትና የመዘግየትን አደጋ ያሳያሉ።",
    ],
  ),
  (
    paragraph: 2,
    titles: ["In Hafsah’s keeping", "في حفظ حفصة", "በሐፍሳ እጅ"],
    text: [
      "Follow the sheets after Zayd finished gathering them. Abu Bakr kept them, then Umar, then Hafsah. Hold on to her name. When copies are needed years later, the story will begin again with a request to borrow those same sheets.",
      "تتبع الصحف بعد جمع زيد. كانت عند أبي بكر ثم عمر ثم حفصة. احفظ اسمها، فسيبدأ خبر النسخ لاحقًا بطلب استعارة تلك الصحف.",
      "ዘይድ የሰበሰቧቸውን ገጾች ይከተሉ። ከአቡበክር ወደ ዑመር፣ ከዚያ ወደ ሐፍሳ ተላለፉ። ስማቸውን ያስታውሱ። ማባዛት ሲያስፈልግ እነዚያኑ ገጾች እንዲያውሱ ይጠየቃሉ።",
    ],
  ),
  // Chapter 33
  (
    paragraph: 1,
    titles: [
      "Where does counting begin?",
      "من أين يبدأ العد؟",
      "ቆጠራው ከየት ይጀምራል?",
    ],
    text: [
      "Sahl’s short report answers one question about the calendar. The arrival in Madinah is the event from which the years were counted. To learn when that convention was adopted we turn to histories of Umar’s leadership. Two dates answer two different questions.",
      "يبيّن خبر سهل أن مبدأ عد السنين هو القدوم إلى المدينة. ولمعرفة متى اعتُمد التأريخ نرجع إلى أخبار خلافة عمر. لكل سؤال تاريخ.",
      "የሰህል ዘገባ ዓመታት ከመዲና መድረስ ጀምረው እንደተቆጠሩ ያሳያል። ቆጠራው መቼ እንደጸደቀ ለማወቅ የዑመርን ዘመን ታሪክ እናነባለን።",
    ],
  ),
  (
    paragraph: 2,
    titles: [
      "The man who asked others",
      "الرجل الذي استشار الناس",
      "ሌሎችን ያማከሩት ሰው",
    ],
    text: [
      "Abd al-Rahman ibn Awf once asked for directions to the market as a newcomer. Years later he was consulting people about who should lead them. What might someone learn about a community by making time to ask and listen?",
      "سأل عبد الرحمن بن عوف يومًا عن السوق وهو وافد، وبعد سنوات استشار الناس فيمن يلي أمرهم. ماذا نتعلم عن الناس حين نسألهم وننصت؟",
      "ዐብዱረሕማን ኢብን ዐውፍ አዲስ መጪ ሆነው የገበያ መንገድ ጠየቁ። ከዓመታት በኋላ ስለ መሪ ምርጫ ሰዎችን አማከሩ። ሰውን ጠይቀን ስናዳምጥ ምን እንማራለን?",
    ],
  ),
  // Chapter 34
  (
    paragraph: 0,
    titles: ["A promise to return them", "وعد بالرد", "ለመመለስ የተገባ ቃል"],
    text: [
      "The request to Hafsah included a promise. Uthman would return the sheets after copies had been made. Look for the moment when the promise is fulfilled. A project affecting whole regions depended on a personal trust being honoured.",
      "اقترن طلب عثمان من حفصة بوعد أن يرد الصحف بعد النسخ. ابحث عن وفائه بالوعد. قام عمل شمل أقاليم على أداء أمانة بين شخصين.",
      "ዑሥማን ሐፍሳን ገጾቹን ሲጠይቁ ከተባዙ በኋላ እንደሚመልሱ ቃል ገቡ። ቃሉ የተፈጸመበትን ይፈልጉ። ብዙ አገሮችን የሚነካ ሥራ በሁለት ሰዎች አደራ ላይ ተመሠረተ።",
    ],
  ),
  (
    paragraph: 1,
    titles: ["Zayd’s second assignment", "مهمة زيد الثانية", "የዘይድ ሁለተኛ ተልዕኮ"],
    text: [
      "Place the two reports about Zayd next to each other. In one he gathered material from different people. In the other he joined a committee working from sheets already gathered. Which question was each project meant to answer?",
      "ضع خبري زيد جنبًا إلى جنب. في الأول يجمع من الناس، وفي الآخر ينسخ مع لجنة من صحف مجموعة. ما الحاجة التي لبّاها كل عمل؟",
      "የዘይድን ሁለት ዘገባዎች ያነጻጽሩ። በአንዱ ከሰዎች ሰበሰቡ። በሌላው ከተሰበሰቡት ገጾች ከኮሚቴ ጋር ገለበጡ። ሁለቱ ሥራዎች ምን ፍላጎት አሟሉ?",
    ],
  ),
  // Chapter 35
  (
    paragraph: 1,
    titles: ["Where an account ends", "حدود الرواية", "የዘገባ ወሰን"],
    text: [
      "A chronicle may tell us where Ali governed and when he died. The motives of everyone involved in those difficult years are much harder to establish. As you read, try separating what a report says from what a reader might infer.",
      "قد يذكر التاريخ مقر حكم علي وسنة وفاته، ويصعب الجزم بدوافع كل من عاش الفتنة. افصل بين ما يقوله الخبر وما يستنتجه القارئ.",
      "ታሪክ ዐሊ የት እንደገዙና መቼ እንዳረፉ ይነግረናል። የሁሉንም ዓላማ ማወቅ ግን ከባድ ነው። ዘገባውን ከአንባቢ ግምት ይለዩ።",
    ],
  ),
  (
    paragraph: 2,
    titles: ["The child beside him", "الصبي إلى جانبه", "ከጎናቸው ያለው ልጅ"],
    text: [
      "Abu Bakrah remembered seeing Hasan beside his grandfather. The Prophet ﷺ spoke of reconciliation through this child. Years later Hasan reached an agreement that brought two groups together. Consider the distance in time between that childhood scene and the responsibility he accepted.",
      "رأى أبو بكرة الحسن إلى جانب جده ﷺ وسمع منه خبر الإصلاح على يديه. وبعد سنوات اتفق الحسن مع معاوية. تأمل ما بين مشهد الطفولة وتلك المسؤولية.",
      "አቡ በክራ ሐሰንን ከአያታቸው ጎን አዩ። ነቢዩ ﷺ በልጁ በኩል ስለሚመጣ ዕርቅ ተናገሩ። ከዓመታት በኋላ ሐሰን ሁለት ወገኖችን ያስማማ ውል ፈጸሙ።",
    ],
  ),
  // Chapter 36
  (
    paragraph: 1,
    titles: ["Who heard it first?", "من سمع أولًا؟", "መጀመሪያ ማን ሰማ?"],
    text: [
      "Return to one report you saved. Find the name of the companion who tells it. Was this person present, repeating another person’s words or answering a question years later? If the text leaves that unclear, you have found a good question for a teacher.",
      "ارجع إلى خبر حفظته وابحث عن اسم الصحابي الذي رواه. هل شهد الواقعة أم نقلها أم أجاب بعد سنوات؟ إن لم يتضح لك فهذه مسألة تسأل عنها معلّمًا.",
      "ወደ አስቀመጡት ዘገባ ይመለሱ። የሶሐባውን ስም ይፈልጉ። በቦታው ነበሩ፣ ከሰው ሰሙ ወይስ ቆይተው ለጥያቄ መለሱ? ግልጽ ካልሆነ መምህር ይጠይቁ።",
    ],
  ),
  (
    paragraph: 2,
    titles: ["Back to Khadijah’s words", "عودة إلى كلمات خديجة", "ወደ ኸዲጃ ቃላት"],
    text: [
      "At the beginning of revelation Khadijah could point to people whose lives were lighter because Muhammad ﷺ had helped them. Close this reading with a name of your own. Who would welcome a visit, a meal or a little of your time this week?",
      "في بدء الوحي ذكرت خديجة من خفّف النبي ﷺ عنهم. اختم قراءتك باسم شخص تعرفه. من يفرح بزيارة أو طعام أو قليل من وقتك هذا الأسبوع؟",
      "ወሕይ ሲጀምር ኸዲጃ ነቢዩ ﷺ የረዷቸውን ሰዎች አስታወሱ። ንባብዎን በሚያውቁት ሰው ስም ይጨርሱ። በዚህ ሳምንት ጉብኝት፣ ምግብ ወይም ጊዜዎ ማንን ያስደስታል?",
    ],
  ),
];
