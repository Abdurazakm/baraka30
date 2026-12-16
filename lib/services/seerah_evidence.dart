import 'seerah_catalog.dart';
import 'seerah_episodes.dart';

/// A few readings deliberately connect scenes across chapters. Include both
/// sets of references so a reader can follow each connection offline.
List<String> episodeSources(int id, String raw) {
  final chapter = id ~/ 3;
  if (id % 3 == 0) return seerahBibliography(chapter, raw);
  final companion = companionReadings[chapter * 2 + id % 3 - 1];
  final other = switch (id) {
    16 => ['Bukhari 3'],
    28 => ['Ibn Hisham, al-Sirah, the pact and its annulment'],
    40 => ['Bukhari 3905'],
    55 => ['Quran 3:144', 'Bukhari 4452–4454'],
    70 => ['Bukhari 7'],
    71 => ['Bukhari 2731–2732'],
    73 => ['Ibn Hisham, al-Sirah, early converts', 'Bukhari 4230'],
    74 => ['Quran 2:125–129'],
    91 => ['Bukhari 680'],
    92 => ['Quran 3:144', 'Bukhari 4452–4454'],
    98 => ['Bukhari 2048'],
    100 || 101 => ['Bukhari 4986'],
    107 => ['Bukhari 3'],
    _ => const <String>[],
  };
  return {
    ...passageSources(chapter, raw, companion.paragraph),
    ...other,
  }.toList();
}
