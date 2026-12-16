import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:baraka30/features/adhkar/data/library.dart';
import 'package:baraka30/features/adhkar/reader.dart';
import 'package:baraka30/features/adhkar/feelings.dart';
import 'package:baraka30/features/adhkar/comfort.dart';
import 'package:baraka30/features/adhkar/night.dart';
import 'package:baraka30/features/adhkar/hands_free.dart';
import 'package:baraka30/features/adhkar/dua_card.dart';
import 'package:baraka30/features/adhkar/amharic.dart';
import 'package:baraka30/services/translation_review.dart';
import 'package:baraka30/services/recitation_downloads.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:baraka30/screens/passage_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_flutter/quran_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Player extends Fake implements AudioPlayer {
  final end = StreamController<void>.broadcast();
  final tracks = <String>[];
  @override
  Stream<void> get onPlayerComplete => end.stream;
  @override
  Future<void> stop() async {}
  @override
  Future<void> pause() async {}
  @override
  Future<void> resume() async {}
  @override
  Future<Duration?> getCurrentPosition() async => Duration.zero;
  @override
  Future<void> dispose() => end.close();
  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #play) {
      tracks.add((invocation.positionalArguments.first as AssetSource).path);
      return Future<void>.value();
    }
    return super.noSuchMethod(invocation);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AdhkarRepository library;
  late SharedPreferences prefs;
  setUpAll(() async {
    library = await AdhkarRepository.load();
    await Quran.initialize();
  });
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });
  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f.first);
    await t.pumpAndSettle();
    await t.tap(f.first);
    await t.pumpAndSettle();
  }

  test(
    'all 27 feelings use real verses, available meanings and matching local Bukhari reports',
    () {
      final rows =
          (jsonDecode(File('assets/data/bukhari.json').readAsStringSync())
                      as List)
                  .last
              as List;
      final content = {for (final row in rows) row[0]: row[3] as String};
      expect(Feeling.values.length, 27);
      for (final f in Feeling.values) {
        final v = topicOf(f);
        expect(
          Quran.getVerse(surahNumber: v.surah, verseNumber: v.verse).text,
          isNotEmpty,
        );
        for (final lang in [QuranLanguage.english, QuranLanguage.amharic]) {
          expect(bundledMeaning(lang, v.surah, v.verse), isNotNull);
        }
        expect(reports.containsKey(v.report), isTrue);
      }
      for (final pair in const {
        43: 'done regularly',
        247: 'ablution',
        1097: 'thankful slave',
        1132: 'Istikhara',
        1261: 'heart is grieved',
        1419: 'patience',
        5428: 'fatigue',
        5882: 'controls himself',
        7122: 'Mercy overcomes',
        7123: 'remember',
        4810: 'hands together',
        3547: 'thirty-three',
      }.entries) {
        expect(
          content[pair.key]!.toLowerCase(),
          contains(pair.value.toLowerCase()),
          reason: 'Bundled Bukhari report ${pair.key}',
        );
      }
    },
  );
  test(
    'night checklist spans midnight and unapproved Amharic aids stay unavailable',
    () async {
      expect(bedtimeKey(DateTime(2026, 12, 17, 3, 59)), '2026-12-16');
      expect(bedtimeKey(DateTime(2026, 12, 17, 4)), '2026-12-17');
      expect(await AmharicAid.load(library.categories.first), isEmpty);
      final x = library.categories.first.entries.first.items.first;
      expect(
        AmharicAid.parse(x, {
          'item': x.id,
          'arabic': 'mismatch',
          'source': 'sample',
          'meaning': 'ሙከራ',
        }),
        isNull,
      );
    },
  );
  testWidgets(
    'bookmarks store references only, and Quran opens the exact passage',
    (t) async {
      Widget root(Feeling? mood) => AppLanguageScope(
        controller: AppLanguageController(),
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ComfortReadings(
                key: ValueKey(mood),
                feeling: mood,
                categories: library.categories,
                open: (c, e) async {},
              ),
            ),
          ),
        ),
      );
      await t.pumpWidget(root(Feeling.angry));
      await t.pumpAndSettle();
      expect(find.text('Quran · 3:134'), findsOneWidget);
      expect(find.textContaining('#5882'), findsOneWidget);
      for (int i = 0; i < 3; i++) {
        await tap(t, find.byTooltip('Save reading'));
      }
      expect(
        prefs.getStringList('comfort.readings'),
        unorderedEquals(['a:entry-000193', 'q:3:134', 'h:5882']),
      );
      await t.pumpWidget(root(null));
      await t.pumpAndSettle();
      expect(find.byTooltip('Remove from saved readings'), findsNWidgets(3));
      await tap(t, find.text('Read verse'));
      final passage = t.widget<PassageScreen>(find.byType(PassageScreen));
      expect((passage.surah, passage.ayah), (3, 134));
    },
  );
  testWidgets(
    'bedtime controls and simple reading leave morning and evening counts alone',
    (t) async {
      final chapter = library.categories[27];
      await t.pumpWidget(
        MaterialApp(
          home: AdhkarDetailScreen(
            category: chapter,
            store: ReadingStore(prefs),
          ),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, find.text('Bedtime checklist'));
      await tap(t, find.text('Make wudu before sleep'));
      expect(prefs.getString('adhkar.bed.0'), bedtimeKey(DateTime.now()));
      expect(prefs.containsKey('adhkar.done.0'), isFalse);
      await tap(t, find.byTooltip('Reading settings'));
      await tap(t, find.text('Night reading'));
      await tap(t, find.text('Simple reading'));
      expect(prefs.getBool('adhkar.sleepDark'), isTrue);
      expect(prefs.getBool('adhkar.simple'), isTrue);
      Navigator.of(t.element(find.text('Night reading'))).pop();
      await t.pumpAndSettle();
      expect(find.byType(NightSky), findsNothing);
      expect(find.byTooltip('Standard reading'), findsOneWidget);
    },
  );
  testWidgets(
    'hands-free queue respects gaps, pause, sleep and manual counts',
    (t) async {
      final player = _Player();
      final chapter = library.categories[132];
      final tracks = sessionTracks(chapter);
      await t.pumpWidget(
        MaterialApp(
          home: HandsFree(
            category: chapter,
            prefs: prefs,
            createPlayer: () => player,
          ),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, find.byTooltip('Play recordings'));
      expect(MediaControls.hasAdhkar, isTrue);
      expect(player.tracks, [endsWith(tracks.first.item.audio!)]);
      await tap(t, find.byTooltip('Pause'));
      await tap(t, find.byTooltip('Resume'));
      player.end.add(null);
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(player.tracks.length, 1);
      await t.pump(const Duration(seconds: 2));
      await t.pumpAndSettle();
      expect(player.tracks.last, endsWith(tracks[1].item.audio!));
      await tap(t, find.text('5 min'));
      await t.pump(const Duration(minutes: 5));
      await t.pumpAndSettle();
      expect(MediaControls.hasAdhkar, isFalse);
      expect(ReadingStore(prefs).completed(chapter, DateTime.now()), 0);
      await t.scrollUntilVisible(
        find.byTooltip('Play recordings'),
        -280,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
      expect(find.byTooltip('Play recordings'), findsOneWidget);
    },
  );
  testWidgets(
    'dua card includes unmodified Arabic and source without sending anything',
    (t) async {
      final e = library.categories.first.entries.first;
      await t.pumpWidget(
        MaterialApp(
          home: DuaCardPage(entry: e, credit: 'test'),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text(e.reference), findsOneWidget);
      expect(find.text(e.items.first.arabic), findsOneWidget);
      expect(find.text('Share image'), findsOneWidget);
    },
  );
}
