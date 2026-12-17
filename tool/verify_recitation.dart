import 'dart:io';
import 'package:baraka30/services/recitation_downloads.dart';
import 'package:baraka30/services/offline_quran_service.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:quran_flutter/quran_flutter.dart';

// A new service must be able to replay without any network request.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  test(
    'EveryAyah recordings survive restart with networking disabled',
    () async {
      await Quran.initialize();
      final folder = await Directory.systemTemp.createTemp('offline-replay');
      addTearDown(() => folder.delete(recursive: true));
      final service = OfflineQuranService(audioDirectory: folder);
      addTearDown(service.close);
      const key = OfflineQuranService.defaultReciterKey;
      final lengths = <(int, int), int>{};
      for (final ref in [
        (1, 1),
        (1, 2),
        (2, 255),
        (37, 152),
        (78, 40),
        (114, 6),
      ]) {
        final bytes = await service.playbackAudio(key, ref.$1, ref.$2);
        expect(bytes.length, greaterThan(128));
        lengths[ref] = bytes.length;
      }
      int requests = 0;
      final offline = OfflineQuranService(
        audioDirectory: folder,
        client: MockClient((_) async {
          requests++;
          throw const SocketException('No connection');
        }),
      );
      addTearDown(offline.close);
      expect(await offline.savedVerses(key), lengths);
      for (final ref in lengths.keys) {
        expect(
          (await offline.playbackAudio(key, ref.$1, ref.$2)).length,
          lengths[ref],
        );
      }
      for (final item in OfflineQuranService.reciterOptions) {
        final bytes = await service.playbackAudio(
          item.key,
          1,
          1,
          requireSaved: true,
        );
        expect(bytes.length, recordingSize(item.key, (1, 1)), reason: item.key);
        final replay = await offline.playbackAudio(item.key, 1, 1);
        expect(replay, orderedEquals(bytes), reason: item.key);
      }
      const surah = RecitationGroup(AudioScope.surah, 1);
      final queue = RecitationDownloads(service);
      addTearDown(queue.dispose);
      await queue.refresh();
      await queue.run(surah);
      expect(queue.problem, isNull);
      expect(queue.done, 7);
      for (final v in surah.verses) {
        final bytes = await offline.playbackAudio(key, v.$1, v.$2);
        expect(bytes.length, recordingSize(key, v));
      }
      expect(requests, 0);
      await offline.removeSavedVerse(key, (1, 1));
      await expectLater(
        offline.playbackAudio(key, 1, 1),
        throwsA(isA<SocketException>()),
      );
      expect(requests, 1);
      expect(
        await offline.offlineAudio(reciterKey: key, surah: 1, ayah: 2),
        isNotNull,
      );
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
