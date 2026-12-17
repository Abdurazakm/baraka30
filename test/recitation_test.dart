import 'package:baraka30/screens/focus_reader.dart';
import 'package:baraka30/widgets/madani_page.dart';
import 'package:baraka30/widgets/edition_page.dart';
import 'package:baraka30/services/listening.dart';
import 'package:baraka30/services/recitation_downloads.dart';
import 'package:baraka30/screens/listening_screen.dart';
import 'dart:io';
import 'dart:async';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:baraka30/screens/quran_screen.dart';
import 'package:baraka30/services/alafasy_preview.g.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:baraka30/services/offline_quran_service.dart';
import 'package:baraka30/services/resource_manifest.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quran_flutter/quran_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Audio extends Fake implements AudioPlayer {
  final durations = StreamController<Duration>.broadcast();
  final completed = StreamController<void>.broadcast();
  @override
  Stream<Duration> get onPositionChanged => const Stream.empty();
  @override
  Stream<Duration> get onDurationChanged => durations.stream;
  final offsets = <Duration?>[];
  final played = <int>[];
  final localFiles = <String>[];
  @override
  Stream<void> get onPlayerComplete => completed.stream;
  @override
  Stream<PlayerState> get onPlayerStateChanged => const Stream.empty();
  @override
  PlayerState get state => PlayerState.playing;
  @override
  Future<void> stop() async {}
  @override
  Future<void> dispose() async {
    await durations.close();
    await completed.close();
  }

  @override
  Future<void> play(
    Source source, {
    double? volume,
    double? balance,
    AudioContext? ctx,
    Duration? position,
    PlayerMode? mode,
  }) async {
    offsets.add(position);
    if (source is DeviceFileSource) {
      localFiles.add(source.path);
    } else {
      played.add((source as BytesSource).bytes.first);
    }
  }
}

class _Files extends OfflineQuranService {
  final requested = <String>[];
  Completer<Uint8List>? pending;
  @override
  Future<Uint8List?> offlineAudio({
    required String reciterKey,
    required int surah,
    required int ayah,
  }) async => null;
  @override
  Future<Uint8List> playbackAudio(
    String key,
    int chapter,
    int verse, {
    bool requireSaved = false,
  }) async {
    requested.add(key);
    if (pending != null) return pending!.future;
    return Uint8List.fromList([verse]);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(Quran.initialize);
  test('Recording catalog covers the Quran and keeps verse pins separate', () {
    final options = OfflineQuranService.reciterOptions;
    expect(options.length, 14);
    expect(
      // Two Maher editions share the same basmala. Cache keys include the edition.
      options
          .map((e) => (e.key, OfflineQuranService.pin(e.key, (1, 1))!))
          .toSet()
          .length,
      14,
    );
    for (final edition in options) {
      expect(OfflineQuranService.pin(edition.key, (114, 7)), isNull);
      for (final v in const RecitationGroup(AudioScope.all, 0).verses) {
        expect(recordingSize(edition.key, v), greaterThan(128));
      }
    }
    final pages = [
      for (int p = 1; p <= 604; p++)
        ...RecitationGroup(AudioScope.page, p).verses,
    ];
    expect(
      pages,
      orderedEquals(const RecitationGroup(AudioScope.all, 0).verses),
    );
    expect(crosses((2, 141), (2, 142), StopAt.juz), isTrue);
    expect(crosses((1, 7), (2, 1), StopAt.page), isTrue);
    expect(adjacent((2, 1), -1), (1, 7));
  });
  test(
    'Hidden readers, decoder errors and late loads cannot stall or revive audio',
    () async {
      SharedPreferences.setMockInitialValues({
        'listen.speed': 0.0,
        'listen.goal': 0,
        'listen.meaning': 'deleted',
      });
      final prefs = await SharedPreferences.getInstance();
      final player = _Audio();
      final files = _Files();
      final errors = <Object>[];
      final animation = Completer<void>();
      final a = Listening(
        player,
        files,
        prefs,
        (_) => animation.future,
        errors.add,
      );
      addTearDown(() async {
        a.dispose();
        await player.dispose();
        files.close();
      });
      expect(a.speed, 1.0);
      expect(a.goal, 10);
      expect(a.meaning, 'Off');
      await a.begin((1, 1)).timeout(const Duration(seconds: 2));
      expect(a.playing, isTrue);
      await a.complete();
      expect(a.current, (1, 2));
      animation.complete();
      player.durations.add(const Duration(milliseconds: -1));
      await Future<void>.delayed(Duration.zero);
      expect(a.duration.value, Duration.zero);
      player.durations.addError(StateError('decoder'));
      player.completed.addError(StateError('decoder'));
      await Future<void>.delayed(Duration.zero);
      expect(errors, hasLength(1));
      expect(a.current, isNull);
      expect(a.playing, isFalse);
      files.pending = Completer<Uint8List>();
      final load = a.begin((1, 3));
      await Future<void>.delayed(Duration.zero);
      expect(a.busy, isTrue);
      await a.stop();
      files.pending!.complete(Uint8List.fromList([3]));
      await load;
      expect(player.played, [1, 2]);
      expect(a.current, isNull);
      files.pending = Completer<Uint8List>();
      final blocked = a.begin((1, 4));
      await Future<void>.delayed(Duration.zero);
      files.pending!.completeError(
        const FormatException('Unavailable recording'),
      );
      await blocked;
      expect(player.played, [1, 2]);
      expect(a.current, isNull);
      expect(errors.last, isA<FormatException>());
    },
  );

  test(
    'Personal audio never claims a verse or enters the download cache',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final player = _Audio();
      final files = _Files();
      final session = Listening(
        player,
        files,
        prefs,
        (_) async => fail('follow'),
        (e) => fail(e.toString()),
      );
      addTearDown(() async {
        session.dispose();
        await player.dispose();
        files.close();
      });
      await session.playPersonal((1, 1), '/private/recording.audio');
      expect(player.localFiles, ['/private/recording.audio']);
      expect(session.personal, isTrue);
      expect(session.playing, isTrue);
      expect(session.timed, isFalse);
      session.duration.value = const Duration(minutes: 2);
      session.position.value = const Duration(seconds: 45);
      await session.skip(1);
      await session.complete();
      expect(session.current, isNull);
      expect(session.position.value, Duration.zero);
      expect(session.duration.value, Duration.zero);
      expect(session.last, isNull);
      expect(files.requested, isEmpty);
      expect(session.list('history'), isEmpty);
    },
  );

  test(
    'Resume offset, English sequence, range loops and stop boundaries',
    () async {
      const key = OfflineQuranService.defaultReciterKey;
      SharedPreferences.setMockInitialValues({
        'listen.offset': ['1:2', key, '2500'],
      });
      final prefs = await SharedPreferences.getInstance();
      final player = _Audio();
      final files = _Files();
      final a = Listening(
        player,
        files,
        prefs,
        (_) async {},
        (e) => fail(e.toString()),
      );
      addTearDown(() async {
        a.dispose();
        await player.dispose();
        files.close();
      });
      await a.begin((1, 2), resume: true);
      expect(player.offsets.first, const Duration(milliseconds: 2500));
      a.english = true;
      await a.complete();
      expect(files.requested.last, englishRecording);
      await a.complete();
      expect(a.current, (1, 3));
      a.english = false;
      a.start = (1, 3);
      a.end = (1, 4);
      a.repeats = 3;
      for (int i = 0; i < 6; i++) {
        await a.complete();
      }
      expect(player.played, [2, 2, 3, 4, 3, 4, 3, 4]);
      expect(a.current, isNull);
      await a.begin((1, 7));
      a.limit = StopAt.surah;
      await a.complete();
      expect(a.current, isNull);
      await a.begin((1, 1), playlist: [(1, 1), (114, 6)]);
      await a.complete();
      expect(a.current, (114, 6));
      await a.complete();
      expect(a.current, isNull);
    },
  );
  testWidgets('Expanded player opens controls and hides the practice text', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final player = _Audio();
    final files = _Files();
    final a = Listening(
      player,
      files,
      prefs,
      (_) async {},
      (e) => fail(e.toString()),
    );
    await tester.pumpWidget(
      AppLanguageScope(
        controller: AppLanguageController(),
        child: MaterialApp(home: ListeningScreen(a, (1, 1), 1)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Practice & review'));
    await tester.tap(find.text('Practice & review'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Hide ayah for recall'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hide ayah for recall'));
    await tester.pumpAndSettle();
    expect(a.hidden, true);
    await tester.drag(find.byType(ListView).first, const Offset(0, 700));
    await tester.pumpAndSettle();
    expect(find.text('Next word'), findsOneWidget);
    await tester.tap(find.text('Next word'));
    await tester.pumpAndSettle();
    expect(a.hints, 1);
    await tester.pumpWidget(const SizedBox());
    a.dispose();
    files.close();
    await player.dispose();
  });
  test('Only the listed preview is allowed and swapped MP3s fail', () async {
    final total = alafasyPreviewHashes.entries.fold<int>(0, (sum, e) {
      expect(e.value.length, Quran.getSurah(e.key).verseCount);
      return sum + e.value.length;
    });
    expect(total, 6236);
    final directory = await Directory.systemTemp.createTemp('audio-test-');
    addTearDown(() => directory.delete(recursive: true));
    int requests = 0;
    final service = OfflineQuranService(
      audioDirectory: directory,
      client: MockClient((request) async {
        requests++;
        expect(
          request.url.toString(),
          'https://everyayah.com/data/Alafasy_128kbps/001001.mp3',
        );
        expect(request.followRedirects, isFalse);
        return http.Response.bytes([255, 251, ...List.filled(240, 1)], 200);
      }),
    );
    addTearDown(service.close);
    const key = OfflineQuranService.defaultReciterKey;
    await expectLater(service.playbackAudio(key, 1, 1), throwsFormatException);
    await expectLater(service.playbackAudio(key, 1, 8), throwsFormatException);
    await expectLater(
      service.playbackAudio('unknown', 1, 1),
      throwsFormatException,
    );
    expect(requests, 1);
    expect(resourceAvailable('audio/$key/1/1'), isFalse);
    await expectLater(service.reviewedAudio(key, 1, 1), throwsFormatException);
    expect(requests, 1);
  });
  for (final focus in [false, true]) {
    testWidgets(
      'Decoded scans stay mounted across page turns (focus = $focus)',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        tester.view.physicalSize = const Size(390, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        await tester.pumpWidget(
          AppLanguageScope(
            controller: AppLanguageController(),
            child: MaterialApp(
              home: focus
                  ? FocusReader(
                      initial: 1,
                      highlights: const {},
                      select: (_) {},
                      changed: (_) {},
                    )
                  : QuranScreen(
                      createPlayer: _Audio.new,
                      createService: _Files.new,
                    ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        Finder page(int n) => find.byWidgetPredicate(
          (w) => w is MadaniPage && w.number == n,
          skipOffstage: false,
        );
        Finder image(int n) => find.descendant(
          of: page(n),
          matching: find.byType(RawImage, skipOffstage: false),
          skipOffstage: false,
        );
        bool loaded(int n) =>
            image(n).evaluate().length == 1 &&
            tester.widget<RawImage>(image(n)).image != null;
        for (int i = 0; i < 500 && (!loaded(1) || !loaded(2)); i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump();
        }
        expect(
          loaded(1),
          isTrue,
          reason: 'The current scan must have a decoded frame.',
        );
        expect(
          loaded(2),
          isTrue,
          reason: 'The next page must be decoded before the swipe.',
        );
        final first = tester.state(page(1)), second = tester.state(page(2));
        void stable() {
          expect(tester.state(page(1)), same(first));
          expect(tester.state(page(2)), same(second));
          expect(loaded(1) && loaded(2), isTrue);
        }

        if (focus) {
          await tester.tap(find.byTooltip('Next page'));
          await tester.pump();
          stable();
          expect(tester.widget<MadaniPage>(find.byType(MadaniPage)).number, 2);
          await tester.tap(find.byTooltip('Previous page'));
          await tester.pump();
          stable();
        } else {
          final drag = await tester.startGesture(const Offset(36, 400));
          for (int i = 0; i < 6; i++) {
            await drag.moveBy(const Offset(50, 0));
            await tester.pump(const Duration(milliseconds: 20));
            stable();
          }
          await drag.up();
          await tester.pumpAndSettle();
          stable();
          expect(tester.getCenter(page(2)).dx, closeTo(195, 1));
          await tester.dragFrom(const Offset(340, 400), const Offset(-290, 0));
          await tester.pumpAndSettle();
          stable();
          expect(tester.getCenter(page(1)).dx, closeTo(195, 1));
        }
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets(
    'Long press plays inside the Mushaf until the user expands the mini player',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final player = _Audio();
      final files = _Files();
      await tester.pumpWidget(
        AppLanguageScope(
          controller: AppLanguageController(),
          child: MaterialApp(
            home: QuranScreen(
              createPlayer: () => player,
              createService: () => files,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final page = find.byWidgetPredicate(
        (w) => w is EditionPage && w.number == 1,
      );
      for (int i = 0; i < 200 && page.evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      Future<void> hold() async {
        final rect = tester.getRect(
          find.descendant(of: page, matching: find.byType(Image)),
        );
        final r = tester.widget<EditionPage>(page).regions.first.bounds.center;
        await tester.longPressAt(
          rect.topLeft + Offset(rect.width * r.dx, rect.height * r.dy),
        );
        await tester.pumpAndSettle();
      }

      await hold();
      await tester.tap(find.byIcon(Icons.record_voice_over_outlined));
      await tester.pumpAndSettle();
      final other = OfflineQuranService.reciterOptions[1];
      await tester.tap(find.text(other.label));
      await tester.pumpAndSettle();
      await hold();
      await tester.tap(find.byIcon(Icons.play_circle_fill));
      await tester.pumpAndSettle();
      expect(files.requested, [other.key]);
      expect(player.played, [1]);
      expect(find.byType(ListeningScreen), findsNothing);
      expect(find.byType(MiniListening), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(MiniListening),
          matching: find.byType(TextButton),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ListeningScreen), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('Network failure stays in the reader and a new tap retries', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final player = _Audio();
    final files = _Files()..pending = Completer<Uint8List>();
    await tester.pumpWidget(
      AppLanguageScope(
        controller: AppLanguageController(),
        child: MaterialApp(
          home: QuranScreen(
            createPlayer: () => player,
            createService: () => files,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> play() async {
      await tester.tap(find.text('Ayah actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('verse-1-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.play_circle_fill));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    await play();
    expect(files.requested, hasLength(1));
    files.pending!.completeError(const SocketException('Offline'));
    await tester.pumpAndSettle();
    expect(find.byType(ListeningScreen), findsNothing);
    expect(find.byType(QuranScreen), findsOneWidget);
    expect(find.textContaining('Check your connection'), findsOneWidget);
    files.pending = null;
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    // The reader hides its controls after 1.8 seconds of inactivity.
    await tester.tapAt(tester.getCenter(find.byType(QuranScreen)));
    await tester.pumpAndSettle();
    await play();
    await tester.pumpAndSettle();
    expect(files.requested, hasLength(2));
    expect(player.played, [1]);
    expect(find.byType(MiniListening), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
  for (final continuous in [false, true]) {
    testWidgets('Play through the reader, continuous = $continuous', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final player = _Audio();
      await tester.pumpWidget(
        AppLanguageScope(
          controller: AppLanguageController(),
          child: MaterialApp(
            home: QuranScreen(
              createPlayer: () => player,
              createService: _Files.new,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ayah actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('verse-1-1')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byIcon(continuous ? Icons.playlist_play : Icons.play_circle_fill),
      );
      await tester.pumpAndSettle();
      expect(player.played, [1]);
      expect(find.byType(ListeningScreen), findsNothing);
      expect(find.byType(MiniListening), findsOneWidget);
      expect(prefs.getString('reader.listened'), '1:1');
      player.completed.add(null);
      await tester.pumpAndSettle();
      expect(player.played, continuous ? [1, 2] : [1]);
      expect(prefs.getString('reader.listened'), continuous ? '1:2' : '1:1');
      await tester.pumpWidget(const SizedBox());
    });
  }
}
