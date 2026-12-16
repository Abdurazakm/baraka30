// Short meanings in Baraka's interface languages. The Arabic remains the
// recitation text. Personal entries never inherit a translation or citation.
const _codes = ['en', 'am', 'ar', 'om', 'ti', 'so'];
const _meanings = {
  'salawat': [
    'O Allah, bless our Prophet Muhammad and grant him peace.',
    'አላህ ሆይ፣ በነብያችን ሙሐመድ ላይ እዝነትና ሰላምን አውርድ።',
    'دعاء بالصلاة والسلام على نبيّنا محمد ﷺ.',
    'Yaa Allaah, Nabiyyii keenya Muhaammad irratti rahmataa fi nageenya buusi.',
    'ኦ ኣላህ፣ ኣብ ነብይና ሙሓመድ ምሕረትን ሰላምን ኣውርድ።',
    'Ilaahow, naxariis iyo nabadgelyo korkiisa yeel Nebigeenna Muxammad.',
  ],
  'repent': [
    'I seek Allah’s forgiveness and turn to Him in repentance.',
    'አላህን ይቅርታ እጠይቃለሁ፣ ወደ እርሱም በንስሐ እመለሳለሁ።',
    'أطلب المغفرة من الله وأرجع إليه تائبًا.',
    'Rabbiin araarama nan kadhadha, gara Isaattis nan deebi’a.',
    'ካብ ኣላህ ምሕረት እልምን፣ ብንስሓ ድማ ናብኡ እምለስ።',
    'Alle ayaan dembi dhaaf weydiisanayaa, xaggiisana waan u toobad keenayaa.',
  ],
  'glory': [
    'Glory be to Allah.',
    'አላህ ከጉድለት የጠራ ነው።',
    'أنزّه الله عن كل نقص.',
    'Rabbiin hir’ina hunda irraa qulqulluu dha.',
    'ኣላህ ካብ ኩሉ ጉድለት ዝጸረየ እዩ።',
    'Alle waa ka nasahan yahay ceeb kasta.',
  ],
  'praise': [
    'All praise belongs to Allah.',
    'ምስጋና ሁሉ ለአላህ ነው።',
    'كل الحمد لله.',
    'Faaruun hundi kan Rabbii ti.',
    'ኩሉ ምስጋና ንኣላህ እዩ።',
    'Mahad oo dhan Alle ayaa iska leh.',
  ],
  'tahlil': [
    'There is no god worthy of worship except Allah.',
    'ከአላህ በቀር በእውነት የሚመለክ የለም።',
    'لا معبود بحق إلا الله.',
    'Rabbiin malee haqaan gabbaramaan hin jiru.',
    'ብዘይካ ኣላህ ብሓቂ ዝምለኽ የለን።',
    'Ilaah xaq lagu caabudo ma jiro Alle mooyee.',
  ],
  'greater': [
    'Allah is greater than all.',
    'አላህ ከሁሉ ይበልጣል።',
    'الله أكبر من كل شيء.',
    'Rabbiin waan hunda caalaa guddaa dha.',
    'ኣላህ ካብ ኩሉ ይዓቢ።',
    'Alle ayaa wax walba ka weyn.',
  ],
  'thanks': [
    'Glory and praise be to Allah.',
    'አላህ የጠራ ነው፣ ምስጋናም ለእርሱ ይገባል።',
    'أنزّه الله وأحمده.',
    'Rabbiin qulqulluu dha, Isa nan faarfadha.',
    'ኣላህ ዝጸረየ እዩ፣ ንዕኡ ድማ አመስግን።',
    'Alle waa nasahan yahay, mahadna Isagaa leh.',
  ],
  'hawqalah': [
    'There is no power or strength except through Allah.',
    'በአላህ እርዳታ እንጂ ኃይልና ብርታት የለም።',
    'لا تحوّل ولا قوّة إلا بعون الله.',
    'Gargaarsa Rabbii malee humnii fi dandeettiin hin jiru.',
    'ብሓገዝ ኣላህ እንተ ዘይኮይኑ ሓይልን ብርታዐን የለን።',
    'Xeelad iyo xoog midna ma jiro haddii uusan Alle ku caawin.',
  ],
  'pair': [
    'Glory and praise be to Allah. Glory be to Allah, the Magnificent.',
    'አላህ የጠራ ነው፣ ምስጋናም ለእርሱ ይገባል። ታላቁ አላህ የጠራ ነው።',
    'أنزّه الله وأحمده، وأنزّه الله العظيم.',
    'Rabbiin qulqulluu dha, Isa nan faarfadha. Rabbiin Guddaan qulqulluu dha.',
    'ኣላህ ዝጸረየ እዩ፣ ንዕኡ ድማ አመስግን። ዓቢ ኣላህ ዝጸረየ እዩ።',
    'Alle waa nasahan yahay, mahadna Isagaa leh. Alle Weyne waa nasahan yahay.',
  ],
};

String dhikrMeaning(String id, String? language) {
  final index = _codes.indexOf(language ?? 'en');
  return _meanings[id]?[index < 0 ? 0 : index] ?? '';
}
