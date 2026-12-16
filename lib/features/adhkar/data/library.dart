import '../../../services/daily_checklist.dart';
import '../reading_type.dart';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef Json = Map<String, dynamic>;

class DhikrItem {
  final String id, arabic, latin, english, context, kind;
  final int target;
  final String? audio;
  final int? durationSeconds;
  final String? stepId;
  const DhikrItem(
    this.id,
    this.arabic,
    this.latin,
    this.english,
    this.context,
    this.kind,
    this.target,
    this.audio, {
    this.durationSeconds,
    this.stepId,
  });
  bool get recitable => target > 0;
  List<String> get fields => [arabic, latin, english, context];
  String get full =>
      [context, arabic, latin, english].where((x) => x.isNotEmpty).join('\n');
}

class Entry {
  final String id, title, reference;
  final List<DhikrItem> items;
  Entry(this.id, this.title, this.reference, this.items);
  late final fields = [
    title,
    reference,
    for (final item in items) ...item.fields,
  ].where((x) => x.isNotEmpty).map(SearchText.new).toList();
  factory Entry.parse(Json e, String view) {
    final id = e['id'] as String;
    final parts = <DhikrItem>[];
    void steps(List sequence, String label, String path) {
      for (final (n, s) in sequence.indexed) {
        final key = '$id.$path.$n';
        final type = s['type'] as String;
        if (type == 'repeat') {
          for (int r = 1; r <= s['times']; r++) {
            steps(
              s['steps'],
              '$label · Round $r of ${s['times']}',
              '$path.$n.r$r',
            );
          }
        } else if (type == 'recitation') {
          final tracks = s['recordings'] as List;
          final role = (s['speaker'] as String?)?.replaceAll('-', ' ') ?? '';
          for (final (j, x) in (s['items'] as List).indexed) {
            final a = x['dua'];
            final track = j == 0 && tracks.isNotEmpty
                ? Uri.parse(tracks.first['url']).pathSegments.last
                : null;
            parts.add(
              DhikrItem(
                '$key.$j',
                a['arabic'],
                a['transliteration'],
                a['translation'],
                [label, role].where((x) => x.isNotEmpty).join(' · '),
                type,
                x['times'] ?? 1,
                track,
                stepId: key,
                durationSeconds: track == null
                    ? null
                    : (tracks.first['durationSeconds'] as num?)?.round(),
              ),
            );
          }
        } else {
          parts.add(
            DhikrItem(
              key,
              s['arabic'] ?? '',
              '',
              s['text'],
              label,
              type,
              0,
              null,
            ),
          );
        }
      }
    }

    if (e['steps'] != null) steps(e['steps'], '', 'main');
    for (final a in e['variations'] ?? []) {
      final code = a['id'];
      if (view.isNotEmpty && code != 'standard' && view != code) continue;
      steps(
        a['steps'],
        [a['label'], a['condition']].whereType<String>().toSet().join(' · '),
        code,
      );
    }
    return Entry(
      id,
      e['title'],
      "Hisn al-Muslim ${e['sourceReference']}",
      parts,
    );
  }
  factory Entry.extra(Json x) {
    final id = 'fh-${x['index'] == 34 ? 'daily' : 'selected'}-${x['index']}';
    return Entry(id, x['title'], x['source'], [
      DhikrItem(
        id,
        x['arabic'],
        x['latin'],
        x['translation'],
        '',
        'recitation',
        1,
        null,
      ),
    ]);
  }
}

class AdhkarCategory {
  final int id;
  final String title, group, scene, accent, image, original, tags;
  final List<Entry> entries;
  AdhkarCategory(Json t, this.original, this.entries)
    : id = t['id'],
      title = t['title'],
      group = t['group'],
      scene = t['scene'],
      accent = t['accent'],
      image = t['image'],
      tags = t['tags'];
  late final terms = [title, tags, original].map(SearchText.new).toList();
}

class SearchText {
  final String original;
  late final String text;
  final offsets = <int>[];
  static final _marks = RegExp(
    r'[\u0640\u064b-\u065f\u0670\u06d6-\u06ed\u0300-\u036fʾʿ’‘\x27]',
  );
  static const _fold = {
    'أ': 'ا',
    'إ': 'ا',
    'آ': 'ا',
    'ٱ': 'ا',
    'ى': 'ي',
    'ā': 'a',
    'ḥ': 'h',
    'ṣ': 's',
    'ḍ': 'd',
    'ṭ': 't',
    'ẓ': 'z',
    'ū': 'u',
    'ī': 'i',
    'ḏ': 'd',
    'ṯ': 't',
    'ḫ': 'h',
    'ġ': 'g',
    'š': 'sh',
  };
  SearchText(this.original) {
    final b = StringBuffer();
    for (int i = 0; i < original.length; i++) {
      final c = original[i].toLowerCase();
      if (_marks.hasMatch(c)) continue;
      final out = _fold[c] ?? c;
      b.write(out);
      for (int j = 0; j < out.length; j++) {
        offsets.add(i);
      }
    }
    offsets.add(original.length);
    text = b.toString();
  }
  (int, int)? match(String q) {
    if (q.isEmpty) return null;
    final start = q == 'wc'
        ? RegExp(r'\bwc\b').firstMatch(text)?.start ?? -1
        : text.indexOf(q);
    return start < 0 ? null : (offsets[start], offsets[start + q.length]);
  }
}

class AdhkarRepository {
  final List<AdhkarCategory> categories;
  AdhkarRepository._(this.categories);
  static Future<AdhkarRepository>? _cached;
  static AdhkarRepository? _ready;
  static Future<AdhkarRepository> load() {
    if (_ready != null) return Future.value(_ready);
    return _pending();
  }

  static Future<AdhkarRepository> _pending() =>
      _cached ??= _load().onError((Object e, StackTrace st) {
        _cached = null;
        Error.throwWithStackTrace(e, st);
      });
  static Future<AdhkarRepository> _load() async {
    final data = await Future.wait(
      [
        'hisn_al_muslim',
        'adhkar_topics',
      ].map((s) => rootBundle.loadString('assets/data/$s.json')),
    );
    return _ready = parse(jsonDecode(data[0]), jsonDecode(data[1]));
  }

  static AdhkarRepository parse(Json d, List topics) {
    final byChapter = <String, List<Json>>{};
    for (final e in d['entries']) {
      (byChapter[e['chapterId']] ??= []).add(e);
    }
    final result = <AdhkarCategory>[];
    for (final Json t in topics) {
      final int id = t['id'];
      if (t['extras'] != null) {
        result.add(
          AdhkarCategory(t, 'Fitrahive', [
            for (final x in t['extras']) Entry.extra(x),
          ]),
        );
        continue;
      }
      final chapter =
          d['chapters'][(id == 135
                  ? 69
                  : id > 132
                  ? 27
                  : id) -
              1];
      final view =
          const {133: 'morning', 134: 'evening', 135: 'milk'}[id] ?? '';
      final entries = <Entry>[];
      for (final e in byChapter[chapter['id']]!) {
        final ref = e['sourceReference'];
        if (id == 135 && ref != '179' ||
            id == 133 && ref == '97' ||
            id == 134 && const {'94', '95'}.contains(ref)) {
          continue;
        }
        final entry = Entry.parse(e, view);
        if (entry.items.isEmpty) throw FormatException('Empty reading $ref');
        entries.add(entry);
      }
      if (id <= 132 && entries.length != chapter['entryCount']) {
        throw FormatException('Chapter $id');
      }
      result.add(AdhkarCategory(t, chapter['title'], entries));
    }
    return AdhkarRepository._(result);
  }
}

class ReadingStore {
  final SharedPreferences prefs;
  ReadingStore(this.prefs);
  late final favorites = (prefs.getStringList('adhkar.saved') ?? []).toSet();
  double get size => AdhkarType(prefs).size;
  bool get arabicOnly => prefs.getBool('adhkar.arabicOnly') ?? false;
  bool get english => prefs.getBool('adhkar.en') ?? true;
  bool get latin => prefs.getBool('adhkar.latin') ?? true;
  String day(DateTime now) => now.toLocal().toIso8601String().split('T').first;
  int count(String key, DateTime now) {
    final saved = prefs.getString('adhkar.count.$key')?.split('/');
    return saved != null && saved.length == 2 && saved.first == day(now)
        ? int.tryParse(saved.last) ?? 0
        : 0;
  }

  Future<bool> change(String key, int n, DateTime now) =>
      prefs.setString('adhkar.count.$key', '${day(now)}/$n');
  bool complete(AdhkarCategory c, Entry entry, DateTime now) {
    final parts = entry.items.where((x) => x.recitable);
    return parts.isNotEmpty &&
        parts.every((x) => count('${c.id}.${x.id}', now) >= x.target);
  }

  int completed(AdhkarCategory c, DateTime now) =>
      c.entries.where((e) => complete(c, e, now)).length;
  int remainingMinutes(AdhkarCategory c, DateTime now) {
    var words = 0;
    for (final e in c.entries) {
      for (final x in e.items.where((x) => x.recitable)) {
        final left = (x.target - count('${c.id}.${x.id}', now)).clamp(
          0,
          x.target,
        );
        words += RegExp(r'\S+').allMatches(x.arabic).length * left;
      }
    }
    // A transparent reading estimate, never a prescribed recitation speed.
    return (words / 90).ceil();
  }

  int resume(AdhkarCategory c, DateTime now) {
    if ((c.id == 133 || c.id == 134) &&
        prefs.getString('adhkar.day.${c.id}') != day(now)) {
      return 0;
    }
    final i = c.entries.indexWhere(
      (e) => e.id == prefs.getString('adhkar.last.${c.id}'),
    );
    return i < 0 ? 0 : i;
  }

  Future<void> remember(AdhkarCategory c, int index, DateTime now) async {
    await prefs.setString('adhkar.last.${c.id}', c.entries[index].id);
    await prefs.setString('adhkar.day.${c.id}', day(now));
  }

  Future<bool> syncDaily(AdhkarCategory c, DateTime now) async {
    if (c.id != 133 && c.id != 134) return false;
    final slot = c.id - 133;
    final name = 'adhkar.done.$slot';
    final today = day(now);
    final done = c.entries.every((e) => complete(c, e, now));
    if ((prefs.getString(name) == today) == done) return false;
    if (!await prefs.setString(name, done ? today : '')) {
      throw StateError('Session save failed');
    }
    await DailyChecklist.syncSessions(prefs, today);
    return true;
  }

  Future<bool> star(String id) {
    if (!favorites.add(id)) favorites.remove(id);
    return prefs.setStringList('adhkar.saved', favorites.toList());
  }
}
