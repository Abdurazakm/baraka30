import 'dart:io';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:typed_data';
import 'package:baraka30/services/recitation_store.dart';
import 'package:baraka30/services/recitation_downloads.dart';
import 'package:baraka30/services/offline_quran_service.dart';
import 'package:baraka30/services/alafasy_sizes.g.dart';
import 'package:baraka30/screens/recitation_downloads_screen.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_flutter/quran_flutter.dart';

class _FakeAudio extends OfflineQuranService {
  final files = <AudioVerse, int>{};
  final requests = <AudioVerse>[];
  AudioVerse? unavailable;
  @override
  Future<Map<AudioVerse, int>> savedVerses(String key) async => Map.of(files);
  @override
  Future<Uint8List> playbackAudio(
    String key,
    int chapter,
    int verse, {
    bool requireSaved = false,
  }) async {
    final ref = (chapter, verse);
    if (!files.containsKey(ref)) {
      requests.add(ref);
      if (unavailable == ref) throw const SocketException('Offline');
      files[ref] = alafasySizes[chapter]![verse - 1];
    }
    return Uint8List(files[ref]!);
  }

  @override
  Future<void> removeSavedVerse(String key, AudioVerse verse) async {
    files.remove(verse);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(Quran.initialize);
  test('Only debug and isolated QA use the internal recording catalog', () {
    expect(internalRecitationCatalog(debug: false, flavor: 'qa'), isTrue);
    expect(
      internalRecitationCatalog(debug: false, flavor: 'production'),
      isFalse,
    );
    expect(internalRecitationCatalog(debug: false, flavor: null), isFalse);
    expect(internalRecitationCatalog(debug: true, flavor: null), isTrue);
  });
  test(
    'Pause keeps finished verses and resumes without duplicate requests',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final audio = _FakeAudio();
      addTearDown(audio.close);
      final queue = RecitationDownloads(audio);
      addTearDown(queue.dispose);
      await queue.restore(prefs);
      const surah = RecitationGroup(AudioScope.surah, 1);
      void pause() {
        if (queue.done == 2 && !queue.stopping) queue.pause();
      }

      queue.addListener(pause);
      await queue.run(surah);
      queue.removeListener(pause);
      expect(queue.paused, surah);
      expect(queue.saved.length, 2);
      expect(prefs.containsKey('listen.job'), isFalse);
      await queue.run(queue.paused!);
      expect(queue.paused, isNull);
      expect(audio.requests, surah.verses);
      expect(queue.saved.length, 7);
      final other = OfflineQuranService.reciterOptions[1].key;
      await queue.select(other, remember: true);
      expect(prefs.getString('offline_reciter_key'), other);
      await queue.select(englishRecording, remember: true);
      expect(prefs.getString('offline_reciter_key'), other);
    },
  );
  test(
    'Saved audio persists across restarts, rejects altered bytes and clears selectively',
    () async {
      final dir = await Directory.systemTemp.createTemp('verse-cache');
      addTearDown(() => dir.delete(recursive: true));
      final store = RecitationStore(directory: dir);
      final mp3 = Uint8List.fromList([255, 251, ...List.filled(220, 2)]);
      final pin = sha256.convert(mp3).toString();
      const verse = (1, 1);
      await store.save('reciter', verse, pin, mp3);
      final restarted = RecitationStore(directory: dir);
      expect(await restarted.read('reciter', verse, pin), orderedEquals(mp3));
      expect(await restarted.read('another', verse, pin), isNull);
      expect(await restarted.inventory('reciter', (_) => null), isEmpty);
      expect(await restarted.inventory('reciter', (_) => pin), {
        verse: mp3.length,
      });
      final file = dir.listSync(recursive: true).whereType<File>().single;
      await file.writeAsBytes([...mp3.take(mp3.length - 1), 3]);
      final scanner = RecitationStore(directory: dir);
      expect(await scanner.inventory('reciter', (_) => pin), isEmpty);
      await file.writeAsBytes([...mp3, 3]);
      expect(await restarted.read('reciter', verse, pin), isNull);
      await restarted.save('reciter', verse, pin, mp3);
      await restarted.remove('reciter', verse, pin);
      expect(await restarted.read('reciter', verse, pin), isNull);
    },
  );
  test(
    'All 30 Juz partition the pinned recording without extra chapter downloads',
    () {
      const all = RecitationGroup(AudioScope.all, 0);
      final refs = [
        for (int n = 1; n <= 30; n++)
          ...RecitationGroup(AudioScope.juz, n).verses,
      ];
      expect(refs, orderedEquals(all.verses));
      expect(refs.length, 6236);
      expect(all.remainingBytes({}), greaterThan(1500000000));
      expect(RecitationGroup(AudioScope.juz, 1).verses.last, (2, 141));
    },
  );
  test(
    'Connection failure, restart, resume and removal preserve completed verses',
    () async {
      final audio = _FakeAudio()..unavailable = (1, 3);
      addTearDown(audio.close);
      const chapter = RecitationGroup(AudioScope.surah, 1);
      final queue = RecitationDownloads(audio);
      await queue.run(chapter);
      expect(queue.problem, DownloadProblem.connection);
      expect(queue.saved.length, 2);
      final resume = RecitationDownloads(audio);
      await resume.refresh();
      expect(resume.saved.length, 2);
      audio.unavailable = null;
      audio.requests.clear();
      await resume.run(chapter);
      expect(audio.requests.first, (1, 3));
      expect(audio.requests.length, 5);
      expect(resume.saved.length, 7);
      await resume.run(chapter, remove: true);
      expect(audio.files, isEmpty);
    },
  );
  testWidgets('Download a Surah and show offline availability', (tester) async {
    final audio = _FakeAudio();
    addTearDown(audio.close);
    final queue = RecitationDownloads(audio);
    await tester.pumpWidget(
      AppLanguageScope(
        controller: AppLanguageController(),
        child: MaterialApp(home: RecitationDownloadsScreen(downloads: queue)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Entire Quran'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.download_outlined).first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Download'));
    await tester.pumpAndSettle();
    expect(queue.saved.length, 7);
    expect(find.text('Available offline'), findsOneWidget);
    await tester.tap(find.text('Saved'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.download_outlined), findsNothing);
  });
}
