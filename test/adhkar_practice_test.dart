import 'package:baraka30/services/notification_service.dart';
import 'package:timezone/timezone.dart' as tz;
import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:baraka30/features/adhkar/data/library.dart';
import 'package:baraka30/features/adhkar/entry_actions.dart';
import 'package:baraka30/features/adhkar/reader.dart';
import 'package:baraka30/features/adhkar/reader_tools.dart';
import 'package:baraka30/features/adhkar/recording_guide.dart';
import 'package:baraka30/features/adhkar/home.dart';
import 'package:baraka30/features/adhkar/visuals.dart';
import 'package:baraka30/services/daily_checklist.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Player extends Fake implements AudioPlayer {
  final done = StreamController<void>.broadcast();
  int plays = 0;
  @override
  Stream<void> get onPlayerComplete => done.stream;
  @override
  Future<void> stop() async {}
  @override
  Future<void> dispose() => done.close();
  @override
  Future<void> setPlaybackRate(double speed) async {}
  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #play) {
      plays++;
      return Future<void>.value();
    }
    return super.noSuchMethod(invocation);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AdhkarRepository repo;
  late SharedPreferences prefs;
  late ReadingStore store;
  test(
    'dated reminders skip completed sessions across midnight, undo and year rollover',
    () {
      const time = TimeOfDay(hour: 19, minute: 30);
      final now = tz.TZDateTime(tz.UTC, 2026, 12, 31, 18);
      final dates = NotificationService.datedSessionTimes(
        now,
        time,
        completed: true,
      );
      expect(dates.length, 30);
      expect(dates.first, tz.TZDateTime(tz.UTC, 2027, 1, 1, 19, 30));
      expect(dates.last, tz.TZDateTime(tz.UTC, 2027, 1, 30, 19, 30));
      expect(
        NotificationService.datedSessionTimes(now, time, completed: false),
        isEmpty,
      );
      expect(
        NotificationService.datedSessionTimes(
          tz.TZDateTime(tz.UTC, 2026, 12, 31, 20),
          time,
          completed: true,
        ),
        isEmpty,
      );
      expect(
        NotificationService.sessionBase(1) - NotificationService.sessionBase(0),
        greaterThanOrEqualTo(30),
      );
    },
  );
  setUpAll(() async {
    repo = await AdhkarRepository.load();
  });
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    store = ReadingStore(prefs);
  });

  Future<void> open(
    WidgetTester t, {
    int chapter = 0,
    Entry? initial,
    _Player? player,
  }) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      MaterialApp(
        home: AdhkarDetailScreen(
          category: repo.categories[chapter],
          store: store,
          initial: initial,
          createPlayer: player == null ? null : () => player,
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f.first);
    await t.pumpAndSettle();
    await t.tap(f.first);
    await t.pumpAndSettle();
  }

  test(
    'word intervals require an exact text match and never fill gaps',
    () async {
      final row = <String, dynamic>{
        'texts': ['one two'],
        'asset': 'assets/data/adhkar-guide-example.mp3',
        'reciter': 'Sample',
        'credit': 'Test only',
        'durationMs': 1000,
        'cues': [
          [0, 300, 0, 0],
          [500, 900, 0, 1],
        ],
      };
      final guide = RecordingGuide.parse(row, ['one two'], 'example.mp3');
      expect(guide.wordAt(0, 0), 0);
      expect(guide.wordAt(0, 300), isNull);
      expect(guide.wordAt(0, 500), 1);
      expect(guide.wordAt(1, 500), isNull);
      expect(guide.wordAt(0, 900), isNull);
      expect(
        () => RecordingGuide.parse(row, ['other'], 'example.mp3'),
        throwsFormatException,
      );
      for (final bad in [
        [
          [0, 600, 0, 0],
          [500, 800, 0, 1],
        ],
        [
          [0, 500, 0, 2],
        ],
        [
          [0, 1001, 0, 0],
        ],
      ]) {
        expect(
          () => RecordingGuide.parse(
            {...row, 'cues': bad},
            ['one two'],
            'example.mp3',
          ),
          throwsFormatException,
        );
      }
      expect(await RecordingGuide.load(repo.categories.first), isEmpty);
    },
  );

  test('folder changes preserve other folders, bookmarks and counts', () async {
    final folders = AdhkarFolders(prefs);
    await store.star('a');
    await store.change('a', 2, DateTime.now());
    await folders.change('Saved', 'a', true);
    await folders.change('Saved', 'a', true);
    await folders.change('Other', 'a', true);
    expect(AdhkarFolders(prefs).all['Saved'], ['a']);
    await folders.change('Saved', null, false);
    expect(folders.all, {
      'Other': ['a'],
    });
    expect(store.favorites, contains('a'));
    expect(store.count('a', DateTime.now()), 2);
  });

  testWidgets(
    'focus, Arabic only, pinch, background and recall preserve entry and count',
    (t) async {
      await open(t);
      final item = repo.categories.first.entries.first.items.first;
      await tap(t, find.byTooltip('Focus mode'));
      expect(find.byType(AdhkarScene), findsNothing);
      await tap(t, find.byTooltip('Arabic only'));
      expect(find.text(item.english), findsNothing);
      expect(find.text(item.arabic), findsOneWidget);
      final center = t.getCenter(find.byType(PinchReading));
      final a = await t.startGesture(center - const Offset(30, 0), pointer: 1);
      final b = await t.startGesture(center + const Offset(30, 0), pointer: 2);
      await b.moveBy(const Offset(32, 0));
      await t.pump();
      await a.up();
      await b.up();
      await t.pumpAndSettle();
      expect(store.size, 44);
      expect(find.text('1 of 4'), findsOneWidget);
      await tap(t, find.byTooltip('Reading settings'));
      await tap(t, find.text('Warm paper'));
      Navigator.of(t.element(find.text('Warm paper'))).pop();
      await t.pumpAndSettle();
      expect(ReadingPaper.current(prefs), ReadingPaper.cream);
      await tap(t, find.byTooltip('Entry options'));
      await tap(t, find.text('Memory practice'));
      expect(find.byType(RecallPractice), findsOneWidget);
      await tap(t, find.text('Hide more'));
      await tap(t, find.text('Reveal next'));
      await tap(t, find.text('Show all'));
      expect(find.text(item.arabic), findsOneWidget);
      expect(find.text('Count · 0/1'), findsOneWidget);
      await tap(t, find.text('Count · 0/1'));
      expect(find.text('Complete · 1/1'), findsOneWidget);
      await tap(t, find.byTooltip('Undo count'));
      expect(find.text('Count · 0/1'), findsOneWidget);
    },
  );

  testWidgets(
    'listen and repeat waits for practice and stops when leaving the page',
    (t) async {
      final player = _Player();
      await prefs.setBool('adhkar.practice', true);
      await prefs.setInt('adhkar.loops', 2);
      await open(t, player: player);
      await tap(t, find.text('Listen · Muhammad Jumah'));
      expect(player.plays, 1);
      player.done.add(null);
      await t.pumpAndSettle();
      expect(find.text('Your turn · Continue'), findsOneWidget);
      await t.pump(const Duration(seconds: 2));
      expect(player.plays, 1);
      await tap(t, find.text('Your turn · Continue'));
      await t.pump(const Duration(seconds: 2));
      await t.pumpAndSettle();
      expect(player.plays, 2);
      expect(find.text('Count · 0/1'), findsOneWidget);
      player.done.add(null);
      await t.pumpAndSettle();
      await tap(t, find.byTooltip('Next entry'));
      await t.pump(const Duration(minutes: 1));
      expect(find.text('Your turn · Continue'), findsNothing);
      expect(player.plays, 2);
    },
  );

  testWidgets(
    'completing the last daily count suppresses the reminder and undo restores it',
    (t) async {
      final c = repo.categories[132], now = DateTime.now();
      final last = c.entries.last.items.where((x) => x.recitable).last;
      expect(store.remainingMinutes(c, now), greaterThan(0));
      for (final e in c.entries) {
        for (final x in e.items.where((x) => x.recitable)) {
          await store.change(
            '${c.id}.${x.id}',
            x == last ? x.target - 1 : x.target,
            now,
          );
        }
      }
      await open(t, chapter: 132, initial: c.entries.last);
      await tap(t, find.textContaining('Count ·'));
      expect(find.text('Morning complete'), findsOneWidget);
      expect(store.remainingMinutes(c, now), 0);
      expect(DailyChecklist.sessionDone(prefs, store.day(now), 0), isTrue);
      await tap(t, find.text('Undo last count'));
      expect(DailyChecklist.sessionDone(prefs, store.day(now), 0), isFalse);
      expect(store.completed(c, now), c.entries.length - 1);
    },
  );

  testWidgets('selecting the second part counts only that part', (t) async {
    final chapter = repo.categories[26];
    final entry = chapter.entries.firstWhere(
      (e) => e.items.where((x) => x.recitable).length > 1,
    );
    final parts = entry.items.where((x) => x.recitable).toList();
    await open(t, chapter: 26, initial: entry);
    final choice = find.textContaining('Select part 2');
    for (var i = 0; i < 20 && choice.evaluate().isEmpty; i++) {
      await t.drag(find.byType(CustomScrollView).first, const Offset(0, -270));
      await t.pumpAndSettle();
    }
    await tap(t, choice);
    await tap(t, find.textContaining('Count ·'));
    expect(store.count('27.${parts[0].id}', DateTime.now()), 0);
    expect(store.count('27.${parts[1].id}', DateTime.now()), 1);
  });

  testWidgets('dashboard, folder membership and source-linked report', (
    t,
  ) async {
    await t.pumpWidget(const MaterialApp(home: AdhkarHomeScreen()));
    await t.pumpAndSettle();
    expect(find.text('Remind me'), findsNWidgets(2));
    await tap(t, find.text('Remind me'));
    expect(find.text('Morning reminder'), findsOneWidget);
    Navigator.of(t.element(find.text('Morning reminder'))).pop();
    await t.pumpAndSettle();
    await tap(t, find.text('Morning'));
    await tap(t, find.byTooltip('Entry options'));
    await tap(t, find.text('Save to folder'));
    await tap(t, find.text('New folder'));
    await t.enterText(find.byType(TextFormField), 'Review');
    await tap(t, find.text('Create & save'));
    expect(
      AdhkarFolders(prefs).all['Review'],
      contains(repo.categories[132].entries.first.id),
    );
    await tap(t, find.text('Done'));
    await tap(t, find.byTooltip('Entry options'));
    await tap(t, find.text('Entry source'));
    expect(find.text('Entry source'), findsOneWidget);
    await tap(t, find.text('Report an issue'));
    expect(find.text('Copy report'), findsOneWidget);
    await tap(t, find.text('Cancel'));
    Navigator.of(t.element(find.text('Entry source'))).pop();
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();
    await tap(t, find.text('Favorites'));
    await tap(t, find.text('Review'));
    expect(find.textContaining('Hisn al-Muslim 75'), findsOneWidget);
  });
}
