import 'models.dart';

Map<Ayah, String> relatedPassages(Ayah a, Reading? reading) => {
  if (reading != null)
    for (final target in reading.references)
      if (target != a) target: reading.edition.title,
};

String studyPrompt(String work) => switch (work) {
  'Ibn Kathir' =>
    'Which Quranic passages does Ibn Kathir bring together? Distinguish his explanation from the reports he transmits.',
  'Al-Tabari' =>
    'Look for the speakers behind each interpretation. Where does Al-Tabari weigh the wording or prefer one reading?',
  "As-Sa'di" =>
    'Which words connect the meaning of the passage to an attitude or an action?',
  'Al-Jalalayn' =>
    'Compare the short glosses with the Arabic. Which words make an implied meaning explicit?',
  'Al-Qurtubi' =>
    'Separate the opinions Al-Qurtubi records from his own conclusions. If he discusses analogy (qiyas), what feature links the two cases?',
  _ =>
    'Compare the wording of this edition with the verse. Which details come from the commentator?',
};

// Editorial exercises, never presented as quotations or legal rulings.
String? reflection(Ayah a) => switch ((a.surah, a.verse)) {
  (1, 1) =>
    'As you begin your next task, pause over the two names of mercy in this verse. How could your first words to someone reflect that mercy?',
  (1, 2) =>
    'Name a blessing you usually take for granted and thank Allah for it today.',
  (1, 3) =>
    'Think of someone whose mistake you can meet with mercy. Choose one kind response.',
  (1, 4) =>
    'Recall one decision you made today. How does remembering the Day of Judgment change what you would do next?',
  (1, 5) =>
    'Before a difficult task, name the help you need and ask Allah for it.',
  (1, 6) =>
    'Bring one real decision to mind the next time you ask for guidance in prayer.',
  (1, 7) =>
    'Recall someone whose conduct you admire. Choose one good habit to learn from them.',
  (2, 3) => 'Set aside part of what you have been given for someone in need.',
  (2, 45 || 153) =>
    'Think of a difficulty you face today. Make time for prayer before you respond.',
  (2, 158) =>
    'What question about walking between Safa and Marwah does the commentary address?',
  (2, 183 || 185) =>
    'Choose a habit of speech to guard during your next fast. At sunset, consider what helped.',
  (2, 186) =>
    'Name a concern you have kept to yourself and bring it to Allah in supplication.',
  (2, 255) =>
    'When you feel tired, reflect on what this verse says about Allah’s care.',
  (2, 282) =>
    'Review a debt you owe. Check that both sides have a clear record of the amount and due date.',
  (3, 92) =>
    'Choose something you value and consider who could benefit if you shared it.',
  (6, 82) || (31, 13) =>
    'How does the commentator explain wrongdoing in this verse? Write down the evidence given for that explanation.',
  (17, 23 || 24) =>
    'Practise a gentler reply to a parent and remember them in your prayers.',
  (49, 12) =>
    'Prepare a respectful phrase to change the subject the next time a conversation turns to backbiting.',
  (93, 9 || 10 || 11) =>
    'Think of a time you needed help. Let that memory shape your next response to someone asking for support.',
  (103, 3) =>
    'Invite a friend to exchange a truthful reminder and encourage each other to be patient this week.',
  (108, 2) => 'Before your next prayer, pause to renew your intention.',
  (112, _) =>
    'Read the whole surah slowly. Which descriptions of Allah help you focus when you turn to Him in prayer?',
  (113 || 114, _) =>
    'Name the harm described in this passage and reflect on what it means to seek refuge with Allah.',
  _ => null,
};
