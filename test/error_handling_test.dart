import 'dart:async';
import 'dart:io';

import 'package:baraka30/features/adhkar/entry_actions.dart';
import 'package:baraka30/screens/reflections.dart';
import 'package:baraka30/screens/journal_gate.dart';
import 'package:baraka30/screens/verse_note.dart';
import 'package:baraka30/services/app_errors.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:baraka30/services/reading_privacy.dart';
import 'package:baraka30/services/recitation_downloads.dart';
import 'package:baraka30/services/offline_quran_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_flutter/quran_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

class _Disk extends SharedPreferencesStorePlatform {
  bool reject = false;
  bool offline = false;
  final data = <String, Object>{};

  @override
  Future<Map<String, Object>> getAll() async {
    if (offline) throw Exception('private data');
    return Map.of(data);
  }

  @override
  Future<bool> setValue(String type, String key, Object value) async {
    if (reject) return false;
    data[key] = value;
    return true;
  }

  @override
  Future<bool> remove(String key) async {
    if (reject) return false;
    data.remove(key);
    return true;
  }

  @override
  Future<bool> clear() async => !reject;
}

class _Audio extends OfflineQuranService {
  _Audio(this.disk);
  final _Disk disk;
  @override
  Future<Uint8List> playbackAudio(
    String key,
    int chapter,
    int verse, {
    bool requireSaved = false,
  }) async {
    disk.reject = true;
    return Uint8List(10);
  }
}

Widget _app(Widget home) => AppLanguageScope(
  controller: AppLanguageController(),
  child: MaterialApp(home: home),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Disk disk;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    disk = _Disk();
    SharedPreferencesStorePlatform.instance = PrivateStore(
      disk,
      encrypt: false,
    );
  });
  tearDown(() => SharedPreferences.setMockInitialValues({}));

  test(
    'messages describe the next step without exposing technical details',
    () {
      const secret = 'private data';
      for (final (error, problem) in <(Object, AppProblem)>[
        (const FileSystemException(secret), AppProblem.storage),
        (TimeoutException(secret), AppProblem.timeout),
        (const SocketException(secret), AppProblem.network),
        (const FormatException(secret), AppProblem.invalid),
        (MissingPluginException(secret), AppProblem.unavailable),
        (
          PlatformException(code: 'PERMISSION_DENIED', message: secret),
          AppProblem.permission,
        ),
        (StateError(secret), AppProblem.unexpected),
      ]) {
        expect(AppProblem.from(error), problem);
        for (final language in AppLanguage.values) {
          final message = problem.message(language);
          expect(message, isNotEmpty);
          expect(message, isNot(contains(secret)));
        }
      }
    },
  );

  test('failed writes, removals and clear cannot report success', () async {
    final p = await SharedPreferences.getInstance();
    disk.reject = true;
    await expectLater(p.setBool('example', true), throwsA(isA<SaveFailure>()));
    await expectLater(p.remove('example'), throwsA(isA<SaveFailure>()));
    await expectLater(p.clear(), throwsA(isA<SaveFailure>()));
    disk.reject = false;
    expect(await p.setBool('example', true), isTrue);
  });

  testWidgets('a journal load failure stays locked until a successful retry', (
    tester,
  ) async {
    disk.offline = true;
    await tester.pumpWidget(_app(const JournalGate(child: Text('My entries'))));
    await tester.pumpAndSettle();
    expect(find.text('My entries'), findsNothing);
    expect(find.textContaining('private data'), findsNothing);
    expect(find.text(AppProblem.load.english), findsOneWidget);
    disk.offline = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('My entries'), findsOneWidget);
  });

  testWidgets(
    'a failed verse note stays editable and retry commits the draft',
    (tester) async {
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => editVerseNote(context, prefs, '1:1'),
                child: const Text('Edit'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), 'My draft');
      disk.reject = true;
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text(AppProblem.storage.english), findsOneWidget);
      expect(find.text('My draft'), findsOneWidget);
      expect(disk.data, isEmpty);
      expect(prefs.containsKey('note.1:1'), isFalse);
      disk.reject = false;
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(disk.data['flutter.note.1:1'], 'My draft');
    },
  );

  test(
    'library initialization recovers from missing assets and can be repeated',
    () async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMessageHandler('flutter/assets', (_) async => null);
      try {
        await expectLater(Quran.initialize(), throwsA(isA<FlutterError>()));
      } finally {
        messenger.setMockMessageHandler('flutter/assets', null);
      }
      await Future.wait([Quran.initialize(), Quran.initialize()]);
      await Quran.initialize();
      expect(Quran.getSurahVersesInPageAsList(1).first.surahNumber, 1);
      expect(Quran.getSurahVersesInJuzAsList(1).first.surahNumber, 1);
    },
  );

  test('recitation queue unlocks if removing a finished job fails', () async {
    await Quran.initialize();
    final service = _Audio(disk);
    addTearDown(service.close);
    final queue = RecitationDownloads(service);
    await queue.restore(await SharedPreferences.getInstance());
    const group = RecitationGroup(AudioScope.surah, 1);
    await queue.run(group);
    expect(queue.busy, isFalse);
    expect(queue.saved, hasLength(7));
    expect(queue.failed, group);
    expect(queue.problem, DownloadProblem.storage);
  });

  test('malformed folders cannot overwrite saved data', () async {
    final p = await SharedPreferences.getInstance();
    const malformed = '{"folder":[2]}';
    await p.setString(AdhkarFolders.key, malformed);
    final folders = AdhkarFolders(p);
    expect(folders.read(), isNull);
    expect(await folders.change('new', '1', true), isFalse);
    expect(p.getString(AdhkarFolders.key), malformed);
  });

  testWidgets('one malformed reflection leaves other entries readable', (
    tester,
  ) async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList('reflection.12345678901', ['short']);
    await p.setStringList('reflection.12345678902', [
      '2026-12-01',
      'Keep reading',
      '',
      '',
      '',
    ]);
    await tester.pumpWidget(_app(Reflections(p, '2026-12-01')));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Some entries could not be read'),
      findsOneWidget,
    );
    expect(find.text('Keep reading'), findsOneWidget);
    expect(p.getStringList('reflection.12345678901'), ['short']);
  });

  test('each shared error has a message in all six app languages', () {
    for (final problem in AppProblem.values) {
      expect(AppLanguage.values.map(problem.message).toSet(), hasLength(6));
    }
  });

  test('a rejected language change does not switch the interface', () async {
    final controller = AppLanguageController();
    disk.reject = true;
    await expectLater(
      controller.setLanguage(AppLanguage.arabic),
      throwsA(isA<SaveFailure>()),
    );
    await controller.load();
    expect(controller.language, AppLanguage.english);
    disk.reject = false;
    await controller.setLanguage(AppLanguage.arabic);
    expect(controller.language, AppLanguage.arabic);
  });
}
