import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:baraka30/appearance.dart';
import 'package:baraka30/features/library/book.dart';
import 'package:baraka30/features/library/catalog.dart';
import 'package:baraka30/features/library/document.dart';
import 'package:baraka30/features/library/essentials.dart';
import 'package:baraka30/features/library/files.dart';
import 'package:baraka30/features/library/history.dart';
import 'package:baraka30/features/library/hub.dart';
import 'package:baraka30/features/library/people.dart';
import 'package:baraka30/features/library/quiz.dart';
import 'package:baraka30/features/library/reader.dart';
import 'package:baraka30/features/library/record.dart';
import 'package:baraka30/features/library/reminders.dart';
import 'package:baraka30/features/library/search.dart';
import 'package:baraka30/features/library/store.dart';
import 'package:baraka30/features/library/subject.dart';
import 'package:baraka30/features/library/subjects.dart';
import 'package:baraka30/features/library/widgets.dart';
import 'package:baraka30/features/streak/records.dart';
import 'package:baraka30/features/streak/store.dart';
import 'package:baraka30/screens/hadith_library.dart';
import 'package:baraka30/screens/quran_screen.dart';
import 'package:baraka30/screens/study_screen.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:baraka30/services/interface_locale.dart';
import 'package:baraka30/services/offline_quran_service.dart';
import 'package:baraka30/widgets/madani_page.dart';
import 'package:baraka30/widgets/passage_view.dart';
import 'package:baraka30/widgets/recovery.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:quran_flutter/quran_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'library_fixture.dart';

class _Audio extends Fake implements AudioPlayer {
  @override
  Stream<Duration> get onPositionChanged => const Stream.empty();
  @override
  Stream<Duration> get onDurationChanged => const Stream.empty();
  @override
  Stream<void> get onPlayerComplete => const Stream.empty();
  @override
  Stream<PlayerState> get onPlayerStateChanged => const Stream.empty();
  @override
  PlayerState get state => PlayerState.stopped;
  @override
  Future<void> stop() async {}
  @override
  Future<void> dispose() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  late LibraryShelf shelf;
  late LibraryFiles files;
  late Directory root;

  setUpAll(() async {
    await Quran.initialize();
    await Quran.loadTranslation(QuranLanguage.english);
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    StreakStore.deliver = (_) async => true;
    StreakStore(prefs).start();
    shelf = LibraryShelf(prefs);
    root = Directory.systemTemp.createTempSync('baraka_library_ui');
  });
  tearDown(() {
    LibraryFiles.shared = null;
    root.deleteSync(recursive: true);
  });

  void use(SampleLibrary sample) =>
      LibraryFiles.shared = files = sample.open(root);

  /// The catalog exactly as the app ships it.
  void shipped() => LibraryFiles.shared = files = LibraryFiles(
    LibraryCatalog.parse(File('assets/data/library.json').readAsStringSync()),
    root,
    MockClient((_) async => fail('Nothing can be requested')),
  );

  /// File reads finish outside the test clock, so let both make progress.
  /// Pages that are still loading are given more time.
  Future<void> settle(WidgetTester tester, [int rounds = 12]) async {
    for (int i = 0; i < 200; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 4)),
      );
      await tester.pump(const Duration(milliseconds: 40));
      if (i >= rounds &&
          find.byType(CircularProgressIndicator).evaluate().isEmpty) {
        return;
      }
    }
  }

  /// Run a saved change to its end while both clocks keep moving.
  Future<void> act(WidgetTester tester, Future<void> Function() work) async {
    var done = false;
    Object? problem;
    work().then((_) => done = true, onError: (Object e) => problem = e);
    for (int i = 0; i < 200 && !done && problem == null; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 2)),
      );
      await tester.pump();
    }
    expect(problem, isNull);
    expect(done, isTrue);
  }

  Future<void> show(
    WidgetTester tester,
    Widget page, {
    AppLanguage language = AppLanguage.english,
    Size size = const Size(400, 800),
    double text = 1,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = AppLanguageController();
    await controller.setLanguage(language);
    await tester.pumpWidget(
      AppLanguageScope(
        controller: controller,
        child: MaterialApp(
          theme: barakaTheme(),
          locale: Locale(language.code),
          supportedLocales: [
            for (final l in AppLanguage.values) Locale(l.code),
          ],
          localizationsDelegates: interfaceDelegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(text)),
            child: child!,
          ),
          home: page,
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target.first);
    await tester.pump();
    await tester.tap(target.first);
    await settle(tester);
  }

  Finder byId(String key) => find.byKey(ValueKey(key));

  group('Before anything is approved', () {
    setUp(shipped);

    testWidgets('the library explains the gap and invents nothing', (
      tester,
    ) async {
      await show(tester, const LibraryHub());
      expect(byId('library-preparing'), findsOneWidget);
      for (final area in LibraryArea.values) {
        await tester.scrollUntilVisible(byId('library-${area.name}'), 120);
      }
      expect(byId('continue-reading'), findsNothing);
      expect(find.text('Downloads'), findsNothing);
      await tester.scrollUntilVisible(byId('library-prophets'), -120);
      await tap(tester, byId('library-prophets'));
      expect(byId('library-unavailable'), findsOneWidget);
      expect(find.text('آدم'), findsOneWidget);
      await tester.enterText(byId('name-search'), 'noah');
      await settle(tester, 4);
      expect(byId('prophet-nuh'), findsOneWidget);
      expect(byId('prophet-adam'), findsNothing);
      await tap(tester, byId('prophet-nuh'));
      expect(byId('library-unavailable'), findsOneWidget);
      expect(byId('read'), findsNothing);
      expect(find.byType(LibraryReader), findsNothing);
    });

    testWidgets('a question leads to topics without a ruling', (tester) async {
      await show(tester, EssentialsSearch(shelf: shelf, files: files));
      await tester.enterText(
        byId('essentials-query'),
        'forgot how many rakahs I prayed',
      );
      await settle(tester, 4);
      expect(byId('no-answer'), findsOneWidget);
      expect(byId('subject-q.rakah-count'), findsOneWidget);
      final list = find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        byId('subject-salah'),
        200,
        scrollable: list,
      );
      await tester.scrollUntilVisible(
        byId('subject-q.rakah-count'),
        -200,
        scrollable: list,
      );
      await tap(tester, byId('subject-q.rakah-count'));
      expect(byId('library-unavailable'), findsOneWidget);
      expect(find.text('Related topics'), findsOneWidget);
      expect(
        find.text(
          'For a ruling on your own situation, ask a qualified scholar.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('an unknown search still offers every topic', (tester) async {
      await show(tester, EssentialsSearch(shelf: shelf, files: files));
      await tester.enterText(byId('essentials-query'), 'zzzz');
      await settle(tester, 4);
      expect(byId('no-answer'), findsOneWidget);
      expect(byId('subject-aqeedah'), findsOneWidget);
    });

    testWidgets('Muhammad ﷺ links to both Seerah choices', (tester) async {
      await show(
        tester,
        SubjectScreen(
          shelf: shelf,
          files: files,
          area: LibraryArea.prophets,
          subject: 'muhammad',
        ),
      );
      expect(byId('daily-stories'), findsOneWidget);
      expect(byId('seerah-library'), findsOneWidget);
      expect(find.text(prophetHonorific), findsNothing);
      await tap(tester, byId('seerah-library'));
      expect(find.byType(SeerahLibraryScreen), findsOneWidget);
    });

    testWidgets('no Companion or collection member is listed', (tester) async {
      await show(tester, SahabaScreen(shelf: shelf, files: files));
      for (final group in CompanionGroup.values) {
        final chip = tester.widget<FilterChip>(
          byId('collection-${group.name}'),
        );
        expect(chip.onSelected, isNull);
      }
      expect(byId('name-search'), findsNothing);
    });

    for (final language in AppLanguage.values) {
      testWidgets('fits large text on a small phone in ${language.name}', (
        tester,
      ) async {
        for (final page in [
          const LibraryHub(),
          EssentialsScreen(shelf: shelf, files: files),
          EssentialsList(
            shelf: shelf,
            files: files,
            section: EssentialsSection.questions,
          ),
          ProphetsScreen(shelf: shelf, files: files),
          SahabaScreen(shelf: shelf, files: files),
          SeerahLibraryScreen(shelf: shelf, files: files),
          MyLearning(shelf: shelf, files: files),
          SubjectScreen(
            shelf: shelf,
            files: files,
            area: LibraryArea.prophets,
            subject: 'muhammad',
          ),
        ]) {
          await tester.pumpWidget(const SizedBox());
          await show(
            tester,
            page,
            language: language,
            size: const Size(320, 640),
            text: 2,
          );
          expect(tester.takeException(), isNull, reason: '$page');
        }
      });
    }
  });

  group('Choosing an edition', () {
    Widget nuh() => SubjectScreen(
      shelf: shelf,
      files: files,
      area: LibraryArea.prophets,
      subject: 'nuh',
    );

    testWidgets('the detailed biography comes first and a choice is kept', (
      tester,
    ) async {
      use(
        SampleLibrary()
          ..edition('short', format: 'short')
          ..edition('full'),
      );
      await show(tester, nuh());
      expect(byId('format-notice'), findsNothing);
      expect(find.textContaining('Detailed biography'), findsWidgets);
      expect(
        shelf.preferred(files.catalog, LibraryArea.prophets, 'en')!.id,
        'full',
      );
      await tap(tester, byId('edition-short'));
      await tap(tester, byId('read'));
      expect(
        tester.widget<LibraryReader>(find.byType(LibraryReader)).edition.id,
        'short',
      );
      expect(shelf.record('full').places, isEmpty);
      expect(shelf.record('short').places.keys, ['c1']);
    });

    testWidgets('a short account is never called a biography in full', (
      tester,
    ) async {
      use(SampleLibrary()..edition('short', format: 'short'));
      await show(tester, nuh());
      expect(byId('format-notice'), findsOneWidget);
      expect(find.textContaining('Only a short biography'), findsOneWidget);
      expect(find.textContaining('Detailed biography ·'), findsNothing);
    });

    testWidgets('selected stories are labelled as stories', (tester) async {
      use(SampleLibrary()..edition('tales', format: 'stories'));
      await show(tester, nuh());
      expect(find.textContaining('Only selected stories'), findsOneWidget);
    });

    testWidgets('another language needs the reader to choose it', (
      tester,
    ) async {
      use(SampleLibrary()..edition('am', language: 'am'));
      await show(tester, nuh());
      expect(byId('library-unavailable'), findsOneWidget);
      expect(byId('read'), findsNothing);
      await tap(tester, find.widgetWithText(ActionChip, 'አማርኛ'));
      expect(byId('read'), findsOneWidget);
      expect(shelf.settings.languages[LibraryArea.prophets], 'am');
    });

    testWidgets('attribution and review open without a connection', (
      tester,
    ) async {
      use(
        SampleLibrary()
          ..edition('full')
          ..offline = true,
      );
      await show(tester, nuh());
      await tap(tester, find.byTooltip('About this book'));
      for (final text in [
        'Sample author',
        'Sample translator',
        'Sample publisher',
        'Sample permission, reference 1',
        'Sample content reviewer',
        'Sample language reviewer',
        'example.org',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
    });
  });

  group('Reading', () {
    LibraryEdition book([String id = 'full']) => files.catalog.edition(id)!;
    Widget reader({String? chapter, String? passage, String id = 'full'}) =>
        LibraryReader(
          key: UniqueKey(),
          shelf: shelf,
          files: files,
          edition: book(id),
          chapter: chapter,
          passage: passage,
        );

    ScrollPosition scrolling(WidgetTester tester) => tester
        .state<ScrollableState>(
          find
              .descendant(
                of: find.byType(LibraryReader),
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position;

    testWidgets('keeps the passage through text size, theme and restart', (
      tester,
    ) async {
      use(SampleLibrary()..edition('full'));
      await show(tester, reader());
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -900),
      );
      await settle(tester);
      final place = shelf.record('full').places['c1']!;
      expect(place.passage, isNot('p1'));
      final before = scrolling(tester).pixels;

      await act(
        tester,
        () => shelf.configure(
          (s) => s.copy(
            type: const LibraryType(
              size: 4,
              spacing: 3,
              paper: LibraryPaper.dark,
            ),
          ),
        ),
      );
      await settle(tester);
      expect(scrolling(tester).pixels, isNot(closeTo(before, 1)));
      Finder passage(String id) => find.textContaining(
        'Sample passage ${id.substring(1)} of c1.',
        findRichText: true,
      );
      expect(tester.getTopLeft(passage(place.passage)).dy, lessThan(160));

      await tester.pumpWidget(const SizedBox());
      await show(tester, reader());
      expect(tester.getTopLeft(passage(place.passage)).dy, lessThan(160));
      expect(shelf.record('full').places['c1']!.passage, place.passage);
    });

    Finder words(String id, [String chapter = 'c1']) => find.textContaining(
      'Sample passage ${id.substring(1)} of $chapter.',
      findRichText: true,
      skipOffstage: false,
    );

    /// The passage that fills the first line below the app bar.
    void expectAtTop(WidgetTester tester, String id) {
      final line = tester.getTopLeft(find.byType(SingleChildScrollView).first);
      final place = tester.getRect(words(id));
      expect(place.top, lessThanOrEqualTo(line.dy + 1));
      expect(place.bottom, greaterThan(line.dy + 1));
    }

    testWidgets('a rotation behind an open page keeps the passage', (
      tester,
    ) async {
      use(SampleLibrary()..edition('full'));
      await act(tester, () => shelf.remember('full', 'c1', 'p8', .2));
      await show(tester, reader());
      expectAtTop(tester, 'p8');
      Navigator.push(
        tester.element(find.byType(LibraryReader)),
        MaterialPageRoute<void>(builder: (_) => const Scaffold()),
      );
      await settle(tester);
      tester.view.physicalSize = const Size(800, 400);
      await settle(tester);
      Navigator.pop(tester.element(find.byType(Scaffold).last));
      await settle(tester);
      expectAtTop(tester, 'p8');
      expect(shelf.record('full').places['c1']!.passage, 'p8');
    });

    testWidgets('a picture that loads late does not move the reader', (
      tester,
    ) async {
      final sample = SampleLibrary();
      sample.edition(
        'full',
        uses: ['display', 'format', 'offline', 'chapters', 'images'],
        chapters: [
          sample.chapter(
            'full',
            'c1',
            images: {
              'plan': {
                'type': 'png',
                ...sample.file('full', 'c1-plan', 'png', SampleLibrary.picture),
              },
            },
            passages: [
              {
                'id': 'p1',
                'kind': 'image',
                'text': 'Sample description',
                'image': 'plan',
              },
              for (int i = 2; i <= 12; i++)
                {
                  'id': 'p$i',
                  'kind': 'text',
                  'text': 'Sample passage $i of c1. ${'Placeholder. ' * 40}',
                },
            ],
          ),
        ],
      );
      use(sample);
      final gate = Completer<void>();
      sample.hold = (path) =>
          path.endsWith('.png') ? gate.future : Future<void>.value();
      await act(tester, () => shelf.remember('full', 'c1', 'p7', .3));
      await show(tester, reader());
      final before = tester.getTopLeft(words('p7')).dy;
      final height = scrolling(tester).maxScrollExtent;
      expect(before, lessThan(120));
      gate.complete();
      // Decoding takes as long as the computer needs.
      for (int i = 0; i < 100; i++) {
        await settle(tester, 4);
        if (scrolling(tester).maxScrollExtent > height + 100) break;
      }
      await settle(tester);
      expect(
        scrolling(tester).maxScrollExtent,
        greaterThan(height + 100),
        reason: 'The picture has loaded above.',
      );
      expect(tester.getTopLeft(words('p7')).dy, closeTo(before, 1));
    });

    testWidgets('opening a detail leaves the words where they are', (
      tester,
    ) async {
      final sample = SampleLibrary();
      sample.edition(
        'full',
        chapters: [
          sample.chapter(
            'full',
            'c1',
            passages: [
              for (int i = 1; i <= 12; i++)
                {
                  'id': 'p$i',
                  'kind': i == 6 ? 'detail' : 'text',
                  if (i == 6) 'label': 'Sample detail',
                  'text': 'Sample passage $i of c1. ${'Placeholder. ' * 40}',
                },
            ],
          ),
        ],
      );
      use(sample);
      await act(tester, () => shelf.remember('full', 'c1', 'p6', .1));
      await show(tester, reader());
      final tile = find.text('Sample detail');
      final before = tester.getTopLeft(tile).dy;
      await tester.tap(tile);
      await settle(tester, 20);
      expect(words('p6'), findsOneWidget);
      expect(tester.getTopLeft(tile).dy, closeTo(before, 1));
    });

    testWidgets('looking at a bookmark does not move the reading place', (
      tester,
    ) async {
      use(SampleLibrary()..edition('full'));
      await act(tester, () => shelf.remember('full', 'c1', 'p5', 0));
      await show(tester, reader(chapter: 'c2', passage: 'p9'));
      expect(tester.getTopLeft(words('p9', 'c2')).dy, lessThan(160));
      expect(shelf.record('full').places.keys, ['c1']);
      await tester.pumpWidget(const SizedBox());
      await settle(tester);
      expect(shelf.record('full').latest(), 'c1');

      // Reading on from there makes it the place to continue from.
      await show(tester, reader(chapter: 'c2', passage: 'p9'));
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -60),
      );
      await settle(tester);
      expect(shelf.record('full').latest(), 'c2');
    });

    testWidgets('the app text size is applied once', (tester) async {
      use(SampleLibrary()..edition('full'));
      addTearDown(() => readingScale.value = 1);
      readingScale.value = 1.5;
      await show(tester, reader(), text: 1.5);
      final text = tester.widget<SelectableText>(
        find.byType(SelectableText).at(1),
      );
      expect(text.style!.fontSize, 17);
      expect(text.textScaler!.scale(17), 25.5);
    });

    testWidgets('a right-to-left book keeps its side in an English app', (
      tester,
    ) async {
      final sample = SampleLibrary();
      sample.edition(
        'full',
        language: 'ar',
        chapters: [
          sample.chapter(
            'full',
            'c1',
            title: 'عنوان',
            passages: [
              for (final kind in ['step', 'text'])
                {'id': kind, 'kind': kind, 'text': 'نص تجريبي طويل ' * 12},
            ],
          ),
        ],
      );
      use(sample);
      await act(tester, () => shelf.note('full', 'c1/text', 'My note'));
      await show(tester, reader());
      final step = tester.getCenter(find.byType(CircleAvatar));
      final body = tester.getCenter(find.byType(SelectableText).first);
      expect(step.dx, greaterThan(body.dx));
      // The reader's own note follows the app.
      expect(
        Directionality.of(tester.element(find.text('My note'))),
        TextDirection.ltr,
      );
    });

    testWidgets('references leave the study and Hadith places alone', (
      tester,
    ) async {
      await prefs.setString('reader.studied', '9:9');
      await prefs.setString('hadith.last', '3:7');
      await prefs.setString('hadith.position', '3:7|1|0.5000');
      await show(
        tester,
        const StudyScreen(initialReference: '2:255', citation: true),
      );
      await settle(tester, 30);
      expect(prefs.getString('reader.studied'), '9:9');
      await tester.pumpWidget(const SizedBox());
      await show(
        tester,
        HadithReader(
          HadithRecord(3, [1, 1, 'نص', 'Sample', 'Sample'], 'Sample'),
          prefs,
          citation: true,
        ),
      );
      await tester.drag(find.byType(PassageView), const Offset(0, -80));
      await settle(tester);
      expect(prefs.getString('hadith.last'), '3:7');
      expect(prefs.getString('hadith.position'), '3:7|1|0.5000');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a work that is only complete opens after its download', (
      tester,
    ) async {
      use(
        SampleLibrary()
          ..edition('full', uses: ['display', 'format', 'offline']),
      );
      await show(tester, reader());
      expect(find.textContaining('one complete download'), findsOneWidget);
      expect(find.byType(RetryPanel), findsNothing);
      await tap(tester, find.byTooltip('Download'));
      for (int i = 0; i < 20 && files.active != null; i++) {
        await settle(tester);
      }
      await settle(tester);
      expect(find.textContaining('Sample heading c1'), findsOneWidget);
    });

    testWidgets('finishing is explicit, counts once and can be undone', (
      tester,
    ) async {
      use(SampleLibrary()..edition('full'));
      final streak = StreakStore(prefs);
      await show(tester, reader());
      // Opening and scrolling earn nothing.
      expect(shelf.record('full').done, isEmpty);
      expect(streak.day(StreakStore.today).activities, isEmpty);
      await tap(tester, byId('finish-chapter'));
      expect(shelf.record('full').done.keys, ['c1']);
      expect(
        streak.day(StreakStore.today).activities,
        contains(StreakActivity.prophets),
      );
      await tap(tester, find.widgetWithText(TextButton, 'Undo'));
      expect(shelf.record('full').done, isEmpty);
      expect(streak.day(StreakStore.today).activities, isEmpty);

      await tap(tester, find.byType(PopupMenuButton<String>));
      await tap(tester, find.text('Finish this reading session'));
      expect(shelf.record('full').done, isEmpty);
      expect(
        streak.day(StreakStore.today).activities,
        contains(StreakActivity.prophets),
      );
    });

    testWidgets('printed citations stay when links are off', (tester) async {
      Finder link(String text) => find.ancestor(
        of: find.text(text),
        matching: find.bySubtype<TextButton>(),
      );
      final sample = SampleLibrary();
      sample.edition(
        'full',
        chapters: [
          sample.chapter(
            'full',
            'c1',
            passages: [
              {
                'id': 'p1',
                'kind': 'text',
                'text': 'Sample',
                'references': [
                  {'printed': 'Printed citation A', 'quran': '1:1-3'},
                  {'printed': 'Printed citation B'},
                  {
                    'printed': 'Reviewer link C',
                    'quran': '1:4',
                    'role': 'related',
                  },
                ],
              },
            ],
          ),
        ],
      );
      use(sample);
      await show(tester, reader());
      expect(link('Printed citation A'), findsOneWidget);
      expect(link('Printed citation B'), findsNothing);
      expect(find.text('Printed citation B'), findsOneWidget);
      expect(find.textContaining('reviewed separately'), findsOneWidget);
      await tap(tester, find.text('Printed citation A'));
      expect(find.text('Cited by the author'), findsOneWidget);
      expect(find.text('Open in the Quran'), findsOneWidget);
      await tester.tapAt(const Offset(200, 20));
      await settle(tester);

      await act(tester, () => shelf.configure((s) => s.copy(links: false)));
      await settle(tester);
      expect(find.text('Printed citation A'), findsOneWidget);
      expect(link('Printed citation A'), findsNothing);
      expect(find.text('Reviewer link C'), findsNothing);
    });

    testWidgets('notes and bookmarks work from the passage options', (
      tester,
    ) async {
      use(SampleLibrary()..edition('full'));
      await show(tester, reader());
      await tap(tester, find.byTooltip('Bookmark'));
      expect(shelf.record('full').bookmarks.keys, ['c1/p1']);
      expect(find.byTooltip('Remove bookmark'), findsOneWidget);

      await act(
        tester,
        () => shelf.highlight('full', 'c1/p2', 0, 'Sample passage'),
      );
      await act(tester, () => shelf.note('full', 'c1/p2', 'My private note'));
      await settle(tester);
      expect(find.text('My private note'), findsOneWidget);
      await tap(tester, find.textContaining('Contents ·'));
      await tap(tester, find.text('Bookmarks and notes'));
      expect(find.textContaining('My private note'), findsOneWidget);
      await tap(tester, find.textContaining('My private note'));
      // It returns to the same reader at the marked passage.
      expect(find.byType(BookScreen), findsNothing);
      expect(find.byType(LibraryReader), findsOneWidget);
    });

    testWidgets('a missing chapter keeps the place and offers the download', (
      tester,
    ) async {
      final sample = SampleLibrary()..edition('full');
      use(sample);
      await act(tester, () => shelf.remember('full', 'c2', 'p6', .5));
      sample.offline = true;
      await show(tester, reader());
      expect(find.byTooltip('Download'), findsOneWidget);
      expect(find.text('Sample chapter c2'), findsWidgets);
      expect(shelf.record('full').places['c2']!.passage, 'p6');
      sample.offline = false;
      await tap(tester, find.text('Retry'));
      expect(
        find.textContaining('Sample passage 6 of c2', findRichText: true),
        findsOneWidget,
      );
      expect(shelf.record('full').places['c2']!.passage, 'p6');
    });

    testWidgets('full screen hides controls and Back returns to them', (
      tester,
    ) async {
      use(SampleLibrary()..edition('full'));
      await show(tester, reader());
      await tap(tester, find.byType(PopupMenuButton<String>));
      await tap(tester, find.text('Full screen'));
      expect(find.byType(AppBar), findsNothing);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.byType(AppBar), findsOneWidget);
      expect(find.byType(LibraryReader), findsOneWidget);
    });

    testWidgets('a damaged private record never blocks the book', (
      tester,
    ) async {
      use(SampleLibrary()..edition('full'));
      await prefs.setString(LibraryRecord.keyFor('full'), '{damaged');
      await show(tester, reader());
      expect(
        find.textContaining('could not be opened. They have not been changed'),
        findsOneWidget,
      );
      expect(prefs.getString(LibraryRecord.keyFor('full')), '{damaged');
    });

    testWidgets('the last chapter leads to the next biography', (tester) async {
      final sample = SampleLibrary();
      sample
        ..edition('nuh', chapters: [sample.chapter('nuh', 'c1')])
        ..edition(
          'musa',
          format: 'stories',
          chapters: [
            sample.chapter('musa', 'c1', subjects: ['musa']),
          ],
        );
      use(sample);
      await show(
        tester,
        LibraryReader(
          shelf: shelf,
          files: files,
          edition: book('nuh'),
          subject: 'nuh',
        ),
      );
      // It names the kind of account, so stories are never called a biography.
      expect(find.text('Next · Musa · Selected stories'), findsOneWidget);
      await tap(tester, byId('next-biography'));
      expect(
        tester.widget<LibraryReader>(find.byType(LibraryReader)).edition.id,
        'musa',
      );
    });

    testWidgets('a right-to-left book and 2x text lay out cleanly', (
      tester,
    ) async {
      final sample = SampleLibrary();
      sample.edition(
        'full',
        language: 'ar',
        uses: ['display', 'format', 'offline', 'chapters', 'quiz'],
        chapters: [
          sample.chapter(
            'full',
            'c1',
            title: 'عنوان تجريبي',
            passages: [
              for (final (i, kind) in const [
                'heading',
                'text',
                'quote',
                'step',
                'step',
                'example',
                'mistake',
                'view',
                'detail',
              ].indexed)
                {
                  'id': 'p$i',
                  'kind': kind,
                  'text': 'نص تجريبي لاختبار العرض. ' * 4,
                  if (kind == 'view') 'label': 'تجربة',
                  if (kind == 'quote') 'notes': ['n1'],
                },
            ],
            footnotes: {
              'n1': {'mark': '(١)', 'text': 'حاشية تجريبية'},
            },
            quiz: [
              {
                'id': 'q1',
                'text': 'سؤال تجريبي',
                'options': ['أ', 'ب'],
                'answer': 0,
              },
            ],
          ),
        ],
      );
      use(sample);
      for (final paper in LibraryPaper.values) {
        await act(
          tester,
          () => shelf.configure((s) => s.copy(type: LibraryType(paper: paper))),
        );
        await tester.pumpWidget(const SizedBox());
        await show(
          tester,
          reader(),
          language: AppLanguage.arabic,
          size: const Size(320, 640),
          text: 2,
        );
        expect(tester.takeException(), isNull, reason: paper.name);
      }
      expect(find.text('(١) حاشية تجريبية'), findsOneWidget);
      expect(find.byType(LibraryQuiz), findsOneWidget);
    });
  });

  group('Islamic Essentials', () {
    SampleLibrary lessons() {
      final sample = SampleLibrary();
      return sample..edition(
        'lessons',
        area: 'essentials',
        format: 'lesson',
        chapters: [
          sample.chapter(
            'lessons',
            'l1',
            title: 'Sample lesson one',
            subjects: ['salah', 'q.rakah-count'],
            level: 'essential',
          ),
          sample.chapter(
            'lessons',
            'l2',
            title: 'Sample lesson two',
            subjects: ['salah'],
            level: 'further',
          ),
        ],
      );
    }

    testWidgets('path, question and search share one lesson', (tester) async {
      use(lessons());
      await show(
        tester,
        SubjectScreen(
          shelf: shelf,
          files: files,
          area: LibraryArea.essentials,
          subject: 'salah',
        ),
      );
      await tap(tester, byId('chapter-l1'));
      await tap(tester, byId('finish-chapter'));
      expect(shelf.record('lessons').done.keys, ['l1']);

      await tester.pumpWidget(const SizedBox());
      await show(
        tester,
        SubjectScreen(
          shelf: shelf,
          files: files,
          area: LibraryArea.essentials,
          subject: 'q.rakah-count',
        ),
      );
      expect(find.text('1 of 1 lessons completed'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Related topics'), 120);

      final found = findChapters(
        files.catalog,
        LibraryArea.essentials,
        'en',
        'forgot how many rakahs',
        AppLanguage.english,
      );
      expect(found.first.$2.id, 'l1');
      expect(
        StreakStore(prefs).day(StreakStore.today).activities,
        contains(StreakActivity.essentials),
      );
    });

    testWidgets('levels filter lessons without hiding the choice', (
      tester,
    ) async {
      use(lessons());
      await show(
        tester,
        SubjectScreen(
          shelf: shelf,
          files: files,
          area: LibraryArea.essentials,
          subject: 'salah',
        ),
      );
      expect(byId('chapter-l2'), findsOneWidget);
      await tap(tester, find.widgetWithText(ChoiceChip, 'Essential knowledge'));
      expect(byId('chapter-l1'), findsOneWidget);
      expect(byId('chapter-l2'), findsNothing);
    });

    test('an offline reminder prefers a saved lesson', () async {
      final sample = lessons();
      use(sample);
      final edition = files.catalog.editions.single;
      await files.chapter(edition, edition.chapters[1]);
      sample.offline = true;
      expect((await nextLesson(shelf, files, edition)).id, 'l2');
      sample.offline = false;
      expect((await nextLesson(shelf, files, edition)).id, 'l1');
    });

    testWidgets('a quiz saves its result apart from the lesson', (
      tester,
    ) async {
      LibraryScore? saved;
      await show(
        tester,
        Scaffold(
          body: LibraryQuiz(
            questions: const [
              LibraryQuestion(
                'q1',
                'Sample question one',
                ['Option q1 A', 'Option q1 B'],
                1,
                null,
              ),
              LibraryQuestion(
                'q2',
                'Sample question two',
                ['Option q2 A', 'Option q2 B'],
                0,
                'Sample explanation',
              ),
            ],
            language: 'en',
            save: (correct, total) async =>
                saved = LibraryScore(correct, total, 1),
          ),
        ),
      );
      await tap(tester, find.text('Option q1 B'));
      expect(saved, isNull);
      await tap(tester, find.text('Option q2 B'));
      expect((saved!.correct, saved!.total), (1, 2));
    });
  });

  group('Finding and saving', () {
    test('a partial search says what it covered', () async {
      use(SampleLibrary()..edition('full'));
      final edition = files.catalog.editions.single;
      await files.chapter(edition, edition.chapters.first);
      final part = await searchBook(files, edition, 'passage 4');
      expect((part.searched, part.total, part.complete), (1, 3, false));
      expect(part.hits.single.passage, 'p4');
      await files.save(LibraryPack.reading('full', edition.chapters));
      final whole = await searchBook(files, edition, 'passage 4');
      expect(whole.complete, isTrue);
      expect(whole.hits.length, 3);
    });

    test('text is searched only where the edition allows it', () async {
      use(
        SampleLibrary()
          ..edition('full', uses: ['display', 'format', 'offline', 'chapters']),
      );
      final edition = files.catalog.editions.single;
      await files.save(LibraryPack.reading('full', edition.chapters));
      final found = await searchBook(files, edition, 'placeholder');
      expect(found.hits, isEmpty);
      expect((found.searched, found.indexed), (0, false));
      expect((await searchBook(files, edition, 'chapter c2')).hits.length, 1);
    });

    test(
      'a book without chapter permission opens only when complete',
      () async {
        use(
          SampleLibrary()
            ..edition('full', uses: ['display', 'format', 'offline']),
        );
        final edition = files.catalog.editions.single;
        await expectLater(
          files.chapter(edition, edition.chapters.first),
          throwsA(isA<LibraryNotSaved>()),
        );
        await files.save(LibraryPack.reading('full', edition.chapters));
        expect(
          (await files.chapter(edition, edition.chapters.first)).passages,
          isNotEmpty,
        );
      },
    );

    testWidgets('downloads show the size first and survive removal', (
      tester,
    ) async {
      use(SampleLibrary()..edition('full'));
      final edition = files.catalog.editions.single;
      await act(tester, () => shelf.note('full', 'c1/p2', 'Mine'));
      await show(
        tester,
        BookScreen(
          shelf: shelf,
          files: files,
          edition: edition,
          tab: BookTab.downloads,
        ),
      );
      expect(find.textContaining('KB'), findsWidgets);
      await tap(tester, find.byTooltip('Download'));
      for (int i = 0; i < 20 && files.active != null; i++) {
        await settle(tester);
      }
      await settle(tester);
      expect(find.textContaining('Saved on this device'), findsWidgets);
      await tap(tester, find.byTooltip('Remove'));
      await tap(tester, find.widgetWithText(FilledButton, 'Remove'));
      expect(find.textContaining('Saved on this device'), findsNothing);
      expect(shelf.record('full').notes['c1/p2']!.text, 'Mine');
    });

    testWidgets('a part can be removed, and every row follows', (tester) async {
      use(SampleLibrary()..edition('full'));
      final edition = files.catalog.editions.single;
      await act(tester, () async {
        await files.chapter(edition, edition.chapters.first);
      });
      Widget row(String id, Iterable<LibraryChapter> chapters) => PackTile(
        key: ValueKey(id),
        files: files,
        pack: LibraryPack.reading(id, chapters),
        title: id,
      );
      await show(
        tester,
        Scaffold(
          body: ListView(
            children: [
              row('book', edition.chapters),
              row('first', edition.chapters.take(1)),
            ],
          ),
        ),
      );
      Finder within(String id, Finder what) =>
          find.descendant(of: byId(id), matching: what);
      // Nothing was paused, so nothing says so.
      expect(find.textContaining('Paused'), findsNothing);
      expect(
        within('book', find.textContaining('saved on this device')),
        findsOneWidget,
      );
      expect(
        within('first', find.textContaining('Saved on this device')),
        findsOneWidget,
      );
      await tap(tester, within('book', find.byTooltip('Remove')));
      expect(find.textContaining('another download'), findsOneWidget);
      await tap(tester, find.widgetWithText(FilledButton, 'Remove'));
      expect(find.textContaining('aved on this device'), findsNothing);
      expect(find.byTooltip('Remove'), findsNothing);
    });

    testWidgets('each mark keeps its own excerpt', (tester) async {
      use(SampleLibrary()..edition('full'));
      final edition = files.catalog.editions.single;
      await act(
        tester,
        () => files.save(LibraryPack.reading('full', edition.chapters)),
      );
      for (final id in ['c1/p2', 'c2/p3']) {
        await act(tester, () => shelf.bookmark('full', id, true));
      }
      await show(
        tester,
        BookScreen(
          shelf: shelf,
          files: files,
          edition: edition,
          tab: BookTab.marks,
        ),
      );
      expect(find.textContaining('Sample passage 2 of c1'), findsOneWidget);
      await act(tester, () => shelf.bookmark('full', 'c1/p2', false));
      await settle(tester);
      expect(find.textContaining('Sample passage 2 of c1'), findsNothing);
      expect(find.textContaining('Sample passage 3 of c2'), findsOneWidget);
    });

    testWidgets('both routes to a Seerah book share one record', (
      tester,
    ) async {
      use(
        SampleLibrary()..edition(
          'seerah-book',
          area: 'seerah',
          volumes: [
            for (final v in ['v1', 'v2'])
              {
                'title': 'Sample volume $v',
                'chapters': [
                  SampleLibrary().chapter(
                    'seerah-book',
                    '$v-c1',
                    subjects: ['muhammad'],
                  ),
                ],
              },
          ],
        ),
      );
      await act(tester, () => shelf.remember('seerah-book', 'v2-c1', 'p1', 0));
      await show(tester, const LibraryHub());
      expect(find.textContaining('Sample volume v2'), findsOneWidget);
      await tap(tester, byId('library-seerah'));
      expect(
        find.textContaining(RegExp('Detailed biography.*2 volumes')),
        findsOneWidget,
      );
      expect(find.textContaining('Sample volume v2'), findsOneWidget);
      expect(
        prefs.getKeys().where((k) => k.startsWith('seerah.')),
        isEmpty,
        reason: 'The daily Seerah series is never touched.',
      );
    });

    testWidgets('Seerah sources and dates are reachable', (tester) async {
      final sample = SampleLibrary();
      sample.edition(
        'life',
        area: 'seerah',
        chapters: [
          sample.chapter('life', 'c1', subjects: ['muhammad']),
        ],
      );
      sample.links.add({
        'id': 'out',
        'area': 'seerah',
        'subjects': ['muhammad'],
        'language': 'en',
        'title': 'Sample original',
        'provider': 'Sample provider',
        'url': 'https://example.org/original',
        'review': SampleLibrary.review,
      });
      sample.events.add({
        'id': 'e1',
        'area': 'seerah',
        'certainty': 'established',
        'source': 'Sample source',
        'titles': {'en': 'Sample event'},
      });
      use(sample);
      await show(tester, SeerahLibraryScreen(shelf: shelf, files: files));
      expect(find.text('External source · Sample provider'), findsOneWidget);
      await tap(tester, find.text('Timeline, family and places'));
      expect(find.text('Sample event'), findsOneWidget);
      expect(find.text('English'), findsNothing);
    });

    testWidgets('a missing translation says that it is in English', (
      tester,
    ) async {
      final sample = SampleLibrary()..edition('full');
      for (final (id, titles) in [
        ('e1', {'en': 'Sample event'}),
        ('e2', {'en': 'Second event', 'am': 'ናሙና'}),
      ]) {
        sample.events.add({
          'id': id,
          'area': 'prophets',
          'certainty': 'established',
          'source': 'Sample source',
          'titles': titles,
        });
      }
      use(sample);
      await show(
        tester,
        HistoryScreen(shelf: shelf, files: files, area: LibraryArea.prophets),
        language: AppLanguage.amharic,
      );
      expect(find.text('Sample event'), findsOneWidget);
      expect(find.text('ናሙና'), findsOneWidget);
      expect(find.text('English'), findsOneWidget);
    });

    testWidgets('history shows sources, doubt and no invented marker', (
      tester,
    ) async {
      final sample = SampleLibrary()..edition('full');
      sample.events.add({
        'id': 'e1',
        'area': 'prophets',
        'certainty': 'disputed',
        'source': 'Sample source, page 9',
        'titles': {'en': 'Sample event'},
        'subjects': ['nuh'],
        'passage': 'full/c2/p3',
      });
      sample.relations.add({
        'id': 'r1',
        'area': 'prophets',
        'certainty': 'established',
        'source': 'Sample source, page 2',
        'titles': {'en': 'Sample relationship'},
        'from': 'ibrahim',
        'to': 'ismail',
      });
      sample.places.add({
        'id': 'l1',
        'area': 'prophets',
        'certainty': 'unknown',
        'source': 'Sample source, page 3',
        'titles': {'en': 'Sample place'},
      });
      use(sample);
      await show(
        tester,
        HistoryScreen(shelf: shelf, files: files, area: LibraryArea.prophets),
      );
      expect(find.text('Scholars differ'), findsOneWidget);
      expect(find.text('Source: Sample source, page 9'), findsOneWidget);
      await tap(tester, find.text('Places'));
      expect(find.byType(HistoryMap), findsNothing);
      expect(find.text('No location is marked'), findsOneWidget);
      await tap(tester, find.text('Family tree'));
      expect(find.text('Ibrahim · Ismail'), findsOneWidget);
      await tap(tester, find.text('Timeline'));
      await tap(tester, find.text('Read the related passage · English'));
      expect(
        tester.widget<LibraryReader>(find.byType(LibraryReader)).passage,
        'p3',
      );
    });
  });

  group('Opening a citation', () {
    const first = Quran.getPageNumber;
    Future<void> open(WidgetTester tester, {(int, int, int)? at}) async {
      await prefs.setInt('quran_current_page', 10);
      await show(
        tester,
        QuranScreen(
          citation: at,
          createPlayer: _Audio.new,
          createService: OfflineQuranService.new,
        ),
      );
    }

    MadaniPage page(WidgetTester tester, int number) => tester
        .widgetList<MadaniPage>(find.byType(MadaniPage, skipOffstage: false))
        .firstWhere((p) => p.number == number);

    /// Longer than the reader needs to spend on a page before it counts.
    Future<void> linger(WidgetTester tester) async {
      for (int i = 0; i < 60; i++) {
        await tester.pump(const Duration(seconds: 2));
      }
      await settle(tester);
    }

    testWidgets('never moves the reader’s own Quran place', (tester) async {
      await open(tester, at: (2, 255, 257));
      final number = first(surahNumber: 2, verseNumber: 255);
      expect(number, isNot(10));
      expect(page(tester, number).highlights, {'2:255', '2:256', '2:257'});
      expect(prefs.getInt('quran_current_page'), 10);
      expect(byId('return-to-book'), findsOneWidget);
      await settle(tester, 60);
      await linger(tester);

      // Turning pages is still only looking, even back on the saved page.
      final pages = tester.widget<PageView>(find.byType(PageView)).controller!;
      for (final target in [number, number + 1, 9, 14]) {
        pages.jumpToPage(target);
        await linger(tester);
      }
      expect(prefs.getInt('quran_current_page'), 10);
      expect(StreakStore(prefs).day(StreakStore.today).activities, isEmpty);
      expect(
        prefs.getKeys().where((k) => k.startsWith('plan.')),
        isEmpty,
        reason: 'No plan page is recorded.',
      );
    });

    testWidgets('moves it only when the reader chooses to read here', (
      tester,
    ) async {
      await open(tester, at: (2, 255, 257));
      await tap(tester, find.text('Start reading this page'));
      final number = first(surahNumber: 2, verseNumber: 255);
      expect(prefs.getInt('quran_current_page'), number);
      expect(page(tester, number).highlights, isEmpty);
    });

    testWidgets('from a list, the way back does not mention a book', (
      tester,
    ) async {
      await show(
        tester,
        QuranScreen(
          citation: (40, 78, 78),
          fromBook: false,
          createPlayer: _Audio.new,
          createService: OfflineQuranService.new,
        ),
      );
      expect(byId('return-to-book'), findsOneWidget);
      expect(find.text('Return to the book'), findsNothing);
      expect(find.text('Back'), findsOneWidget);
    });

    testWidgets('leaves the usual reader unchanged', (tester) async {
      await open(tester);
      expect(byId('return-to-book'), findsNothing);
      tester.widget<PageView>(find.byType(PageView)).controller!.jumpToPage(10);
      await settle(tester, 60);
      expect(prefs.getInt('quran_current_page'), 11);
      // The same time on a page does count in ordinary reading.
      await linger(tester);
      expect(
        StreakStore(prefs).day(StreakStore.today).activities,
        contains(StreakActivity.quran),
      );
    });
  });

  group('Reminders', () {
    final calls = <MethodCall>[];
    setUp(() {
      calls.clear();
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      LibraryReminders.request = () async {};
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        const MethodChannel('dexterous.com/flutter/local_notifications'),
        (call) async {
          calls.add(call);
          return call.method == 'initialize' ? true : null;
        },
      );
      messenger.setMockMethodCallHandler(
        const MethodChannel('flutter_timezone'),
        (_) async => 'Africa/Addis_Ababa',
      );
    });
    tearDown(() => debugDefaultTargetPlatformOverride = null);

    test('each area is scheduled, routed and removed on its own', () async {
      use(SampleLibrary()..edition('full'));
      final catalog = files.catalog;
      await LibraryReminders.set(prefs, catalog, LibraryArea.prophets, 1170);
      final set = calls.where((c) => c.method == 'zonedSchedule').single;
      expect(set.arguments['id'], 7601);
      expect(set.arguments['payload'], 'library/prophets');
      expect(set.arguments['scheduledDateTime'], contains('T19:30'));
      expect(
        LibraryReminders.areaOf(set.arguments['payload']),
        LibraryArea.prophets,
      );
      expect(LibraryReminders.areaOf('streak'), isNull);
      expect(LibraryReminders.areaOf('library/else'), isNull);
      expect(LibraryReminders.read(prefs), {LibraryArea.prophets: 1170});

      calls.clear();
      await LibraryReminders.set(prefs, catalog, LibraryArea.prophets, null);
      expect(calls.where((c) => c.method == 'zonedSchedule'), isEmpty);
      expect(
        calls.where((c) => c.method == 'cancel').map((c) => c.arguments['id']),
        containsAll([7600, 7601, 7602, 7603]),
      );
      expect(prefs.containsKey(LibraryReminders.key), isFalse);
    });

    test('a withdrawn area stops reminding', () async {
      use(SampleLibrary()..edition('full'));
      await LibraryReminders.schedule(
        prefs,
        LibraryCatalog.parse(jsonEncode({'version': 1, 'revision': ''})),
        {LibraryArea.prophets: 600},
      );
      expect(calls.where((c) => c.method == 'zonedSchedule'), isEmpty);
    });
  });

  testWidgets('a reminder opens the saved passage of the last book', (
    tester,
  ) async {
    use(
      SampleLibrary()
        ..edition('full')
        ..edition('short', format: 'short'),
    );
    await act(tester, () => shelf.remember('short', 'c2', 'p8', 0));
    await show(tester, const LibraryResume(LibraryArea.prophets));
    final reader = tester.widget<LibraryReader>(find.byType(LibraryReader));
    expect((reader.edition.id, reader.chapter), ('short', 'c2'));
    expect(shelf.record('short').places['c2']!.passage, 'p8');
  });

  testWidgets('a reminder for an empty area opens the area', (tester) async {
    shipped();
    await show(tester, const LibraryResume(LibraryArea.sahaba));
    expect(find.byType(SahabaScreen), findsOneWidget);
  });
}
