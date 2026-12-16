/// Original, source-linked readings. Chapter keys and the three paragraph
/// anchors stay aligned with the bundled edition for existing highlights.
/// Keep the original asset pinned so old offline copies continue to verify.
const seerahPilots = <int, List<String>>{
  0: [
    'Begin in a valley with no fields. A mother, a nursing child, some dates and a little water. When Hajar learned that Allah had directed Ibrahim to leave them there, she trusted that He would care for them. Out of their sight, Ibrahim raised his hands. He asked Allah to help his descendants establish prayer, to send them fruit and to turn people’s hearts towards them.',
    'The water ran out. From Safa, Hajar looked for someone who could help. She saw nobody. She crossed the valley to Marwah and looked again. Seven times she made the crossing. Ibn Abbas tells how water appeared at Zamzam. Later, travellers noticed a bird circling where they knew of no water. They sent scouts ahead. Soon Hajar had neighbours.',
    'Years later, Ibrahim and his son Ismail raised the foundations of the House together. As they worked, they asked Allah to accept what they were doing. Listen to how far their prayer reaches. They asked for a messenger to come from among their descendants, to recite Allah’s verses to them, teach them and purify them.',
  ],
  4: [
    'Usually, when Muhammad ﷺ came home to Khadijah from the cave of Hira, he came for more provisions. He would take enough food for several nights of worship, then return to her again. Aishah begins her account with the true dreams he had seen and his growing love of solitude.',
    'One day in the cave, an angel came to him and told him to recite. The opening verses of Al-Alaq speak of the Lord who creates, who teaches by the pen, who teaches people what they did not know. This time, Muhammad ﷺ came home trembling. He asked to be covered. When his fear had eased, he told Khadijah what had happened.',
    'She reminded him of the life she knew. He kept close to his family, welcomed guests and helped people in distress. She was certain Allah would never disgrace him. Then she took him to her cousin Waraqah ibn Nawfal. Waraqah recognized the angel sent to Musa and spoke of a day when his own people would drive him out. Would they really make him leave?',
  ],
  5: [
    'For a time, revelation paused. Then, as the Prophet ﷺ walked, he heard a voice above him. He looked up. There was the angel he had seen at Hira. Frightened, he went home and asked to be wrapped up. The verses that came addressed the one wrapped in his garment. He was to rise and warn, honour his Lord and persevere.',
    'Who heard the message in those early days? The story takes us back to Khadijah. She believed him. Ali ibn Abi Talib, Zayd ibn Harithah and Abu Bakr were also among the earliest Muslims. Accounts differ about the exact order in which they believed.',
    'There was work to do at night, too. The opening of Al-Muzzammil calls for time spent standing in prayer and for slow, measured recitation. Try reading those verses aloud. The pace of the words gives us a glimpse of how the Prophet ﷺ was prepared for the demands of the day.',
  ],
  8: [
    'What would it mean to leave Makkah and cross the sea? Some of the earliest Muslims sought refuge in Abyssinia, in the kingdom of the Negus. The early biographies describe more than one departure. They remember Jaʿfar ibn Abi Talib speaking for the emigrants, although lists of travellers and dates vary.',
    'Years later, Asma bint Umays was visiting Hafsah when she heard a claim that those who had reached Madinah first were closer to the Prophet ﷺ. Asma had lived through the distance and fear of those years abroad. She took the question to the Prophet himself. He recognized two migrations for the people who had crossed the sea.',
    'The ties across the water lasted. When the Negus died, the Prophet ﷺ told his companions and led them in the funeral prayer. Far from the land where their host had lived, the community gathered to pray for him.',
  ],
  13: [
    'The visit came at noon. Aishah remembered how unusual that was. The Prophet ﷺ usually visited Abu Bakr’s family in the morning or evening. Now he brought word that he had permission to leave Makkah. Abu Bakr wanted to know whether they would travel together. They would. As the family packed food, Asma cut a strip from her waistband to tie the bag.',
    'For three nights the two companions stayed in a cave on Mount Thawr. Abdullah, Abu Bakr’s son, brought them news. Amir ibn Fuhayrah tended the flock and brought the animals near so the travellers could have milk. A guide who knew the way was to meet them with their mounts.',
    'The Quran takes us inside the cave to a moment of reassurance. Allah was with them. Aishah’s account lets us see the work of the household outside it. Think back to that small strip of cloth. Even the person who tied the bag had a part in the journey.',
  ],
};

/// Reading time is an estimate, never used to award progress.
int storyMinutes(Iterable<String> passage, int language) {
  final words = passage
      .join(' ')
      .split(RegExp(r'\s+'))
      .where((s) => s.isNotEmpty)
      .length;
  final pace = [155, 125, 110][language];
  return (words / pace).ceil().clamp(1, 999);
}
