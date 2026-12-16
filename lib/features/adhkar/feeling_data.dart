import 'data/library.dart';

/// Editorial navigation, never a new religious text or a prescribed practice.
/// Chapter + entry number keeps each suggestion attached to its original context.
typedef ReadingLink = ({int chapter, int number, String label});
typedef OpenReading = Future<void> Function(AdhkarCategory, Entry);

enum Feeling {
  happy('Happy', '😄', [
    (chapter: 106, number: 218, label: 'Receiving good news'),
    (chapter: 123, number: 242, label: 'Expressing gratitude after good news'),
  ]),
  grateful('Grateful', '🥰', [
    (chapter: 130, number: 264, label: 'Praising Allah'),
    (chapter: 87, number: 198, label: 'Thanking someone who helped you'),
  ]),
  calm('Calm', '😌', [
    (chapter: 130, number: 256, label: 'Words of praise'),
    (chapter: 130, number: 260, label: 'Remembering Allah'),
  ]),
  worried('Worried', '😟', [
    (chapter: 34, number: 121, label: 'Anxiety and sorrow'),
    (chapter: 43, number: 139, label: 'Asking for ease in difficulty'),
  ]),
  sad('Sad', '😢', [
    (chapter: 34, number: 120, label: 'Worry and grief'),
    (chapter: 35, number: 123, label: 'Seeking mercy in distress'),
  ]),
  lonely('Lonely', '🥺', [
    (chapter: 30, number: 113, label: 'Feeling alone at bedtime'),
    (chapter: 34, number: 121, label: 'When there is also worry or sorrow'),
  ]),
  angry('Angry', '😠', [
    (chapter: 82, number: 193, label: 'Seeking refuge when angry'),
  ]),
  afraid('Afraid', '😨', [
    (chapter: 126, number: 245, label: 'Feeling frightened'),
    (chapter: 30, number: 113, label: 'Fear at bedtime'),
  ]),
  overwhelmed('Overwhelmed', '😣', [
    (chapter: 35, number: 122, label: 'In times of distress'),
    (chapter: 43, number: 139, label: 'When something feels difficult'),
  ]),
  disappointed('Disappointed', '😞', [
    (chapter: 46, number: 144, label: 'When plans fall through'),
    (chapter: 106, number: 218, label: 'Receiving unwelcome news'),
  ]),
  regretful('Regretful', '😔', [
    (chapter: 129, number: 250, label: 'Seeking forgiveness'),
    (chapter: 44, number: 140, label: 'After committing a sin'),
  ]),
  restless('Restless', '😩', [
    (chapter: 29, number: 112, label: 'Stirring during the night'),
    (chapter: 28, number: 105, label: 'Before going to sleep'),
  ]),
  stressed('Stressed', '😰', [
    (chapter: 34, number: 121, label: 'Worry and strain'),
    (chapter: 43, number: 139, label: 'When a task feels difficult'),
  ]),
  confused('Confused', '😕', [
    (chapter: 26, number: 74, label: 'Istikhara when making a decision'),
    (chapter: 130, number: 263, label: 'Asking for guidance'),
  ]),
  grieving('Grieving', '😭', [
    (chapter: 53, number: 154, label: 'When tragedy strikes'),
    (chapter: 34, number: 120, label: 'Worry and grief'),
  ]),
  tired('Tired', '😴', [
    (chapter: 28, number: 106, label: 'Remembrance before sleep'),
    (chapter: 28, number: 105, label: 'Lying down to sleep'),
  ]),
  hopeful('Hopeful', '🤗', [
    (chapter: 130, number: 263, label: 'Asking for mercy and guidance'),
    (chapter: 35, number: 123, label: 'Hope in times of distress'),
  ]),
  emotional('Emotional', '🥹', [
    (chapter: 130, number: 256, label: 'Words of praise'),
    (chapter: 34, number: 121, label: 'When you also feel sorrow'),
  ]),
  embarrassed('Embarrassed', '😳', [
    (chapter: 130, number: 263, label: 'Asking for guidance'),
    (chapter: 46, number: 144, label: 'When things do not go as planned'),
  ]),
  frustrated('Frustrated', '😤', [
    (chapter: 43, number: 139, label: 'Asking for ease'),
    (chapter: 82, number: 193, label: 'When frustration turns to anger'),
  ]),
  loved('Loved', '😍', [
    (
      chapter: 89,
      number: 200,
      label: 'Responding to love for the sake of Allah',
    ),
    (chapter: 87, number: 198, label: 'Thanking someone for their kindness'),
  ]),
  unwell('Unwell', '🤒', [
    (chapter: 124, number: 243, label: 'When feeling physical pain'),
    (chapter: 130, number: 263, label: 'Asking for well-being'),
  ]),
  heartbroken('Heartbroken', '💔', [
    (chapter: 34, number: 120, label: 'Sorrow and grief'),
    (chapter: 35, number: 123, label: 'In times of distress'),
  ]),
  nervous('Nervous', '😬', [
    (chapter: 43, number: 139, label: 'Asking for ease'),
    (chapter: 126, number: 245, label: 'When you feel frightened'),
  ]),
  distracted('Distracted', '🤯', [
    (chapter: 42, number: 138, label: 'Distraction during prayer'),
    (chapter: 130, number: 260, label: 'Remembering Allah'),
  ]),
  guilty('Guilty', '😥', [
    (chapter: 129, number: 250, label: 'Seeking forgiveness'),
    (chapter: 44, number: 140, label: 'After a sin'),
  ]),
  peaceful('Peaceful', '🕊️', [
    (chapter: 130, number: 254, label: 'Praising Allah'),
    (chapter: 130, number: 257, label: 'Words of remembrance'),
  ]);

  const Feeling(this.label, this.emoji, this.links);
  final String label;
  final String emoji;
  final List<ReadingLink> links;

  Iterable<({String label, AdhkarCategory chapter, Entry entry})> suggestions(
    List<AdhkarCategory> categories,
  ) sync* {
    for (final link in links) {
      final chapter = categories.where((c) => c.id == link.chapter).firstOrNull;
      if (chapter == null) continue;
      final id = 'entry-${link.number.toString().padLeft(6, '0')}';
      final entry = chapter.entries
          .where(
            (e) => e.id == id && e.reference == 'Hisn al-Muslim ${link.number}',
          )
          .firstOrNull;
      if (entry != null) {
        yield (label: link.label, chapter: chapter, entry: entry);
      }
    }
  }
}
