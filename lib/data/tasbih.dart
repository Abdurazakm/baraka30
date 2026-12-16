part 'fitrahive.g.dart';

class Phrase {
  final String id, arabic, latin, title, group, index, source;
  const Phrase(
    this.id,
    this.arabic,
    this.latin,
    this.title,
    this.group,
    this.index,
    this.source,
  );
  String get origin => '$fitrahiveUrl/$group/en.json';
}

// dart format off
const guidedSets = [
  BeadSet('after','After prayer','ከሰላት በኋላ',{'glory':33,'praise':33,'greater':33,'unity':1},'muslim:597a'),
  BeadSet('alternate','After prayer · alternative','ከሰላት በኋላ · ሌላ አማራጭ',{'glory':33,'praise':33,'greater':34},'muslim:596'),
  BeadSet('peace','After prayer · forgiveness','ከሰላት በኋላ · ይቅርታ',{'forgive':3,'peace':1},'muslim:591'),
  BeadSet('sleep','Before sleep','ከመተኛት በፊት',{'greater':34,'glory':33,'praise':33},'muslim:2727a'),
  BeadSet('daily','Daily practice','ዕለታዊ ልምምድ',{'thanks':100,'unity':100},'muslim:2691'),
  BeadSet('morning','Morning','ጠዋት',{'thanks':100},'muslim:2692'),
  BeadSet('evening','Evening','ማታ',{'thanks':100},'muslim:2692'),
  BeadSet('dawn','Morning · three times','ጠዋት · ሦስት ጊዜ',{'creation':3},'muslim:2726a'),
];
// dart format on

class BeadSet {
  final String id, en, am, source;
  final Map<String, int> targets;
  const BeadSet(this.id, this.en, this.am, this.targets, this.source);
  int get total => targets.values.fold(0, (a, b) => a + b);
  String get key => targets.isEmpty
      ? 'tasbih.personal.count'
      : 'tasbih.v1.$id.${targets.entries.map((e) => "${e.key}-${e.value}").join(".")}';
  ({int index, int count, Phrase phrase, int goal})? position(int taps) {
    var rest = taps.clamp(0, total), i = 0;
    for (final entry in targets.entries) {
      if (rest < entry.value || i == targets.length - 1) {
        return (
          index: i,
          count: rest,
          phrase: tasbihPhrases.firstWhere((p) => p.id == entry.key),
          goal: entry.value,
        );
      }
      rest -= entry.value;
      i++;
    }
    return null;
  }
}

const freeSet = BeadSet('free', 'Free counter', 'ነፃ ቆጣሪ', {}, '');
