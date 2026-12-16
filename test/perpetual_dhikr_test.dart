import 'dart:convert';
import 'dart:io';

import 'package:baraka30/appearance.dart';
import 'package:baraka30/features/adhkar/dhikr_reminders.dart';
import 'package:baraka30/features/adhkar/dhikr_audio.dart';
import 'package:baraka30/features/adhkar/dhikr_meanings.dart';
import 'package:baraka30/features/adhkar/dhikr_week.dart';
import 'package:baraka30/features/adhkar/quick_dhikr.dart';
import 'package:baraka30/features/adhkar/reader_focus.dart';
import 'package:baraka30/features/adhkar/perpetual.dart';
import 'package:baraka30/screens/reminders_screen.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:baraka30/services/notification_service.dart';
import 'package:baraka30/services/prayer_schedule.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(tz.initializeTimeZones);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'nine pinned tracks match catalogue Arabic and every language has a meaning',
    () async {
      final catalogue = jsonDecode(
        await rootBundle.loadString('assets/data/hisn_al_muslim.json'),
      );
      final recordings = <String, String>{};
      void index(dynamic value) {
        if (value is List) {
          for (final part in value) {
            index(part);
          }
        } else if (value is Map) {
          if (value['type'] == 'recitation') {
            for (final r in value['recordings']) {
              recordings[r['url'].split('/').last] = (value['items'] as List)
                  .map((item) => item['dua']['arabic'])
                  .join(' ');
            }
          }
          for (final child in value.values) {
            index(child);
          }
        }
      }

      index(catalogue);
      String normalize(String text) => text
          .replaceAll(RegExp('[أإآٱ]'), 'ا')
          .replaceAll(RegExp('[^ء-ي]'), '')
          .replaceAll('ـ', '');
      for (final phrase in everydayPhrases) {
        final file = 'OD-${dhikrTracks[phrase.id]!.$1}.mp3';
        expect(
          normalize(recordings[file]!),
          normalize(phrase.arabic),
          reason: file,
        );
        final audio = await dhikrAudio(phrase.id);
        expect(audio, isNotEmpty);
        final notification = File(
          'android/app/src/main/res/raw/dhikr_${phrase.id}.mp3',
        );
        expect(
          notification.readAsBytesSync(),
          orderedEquals(audio),
          reason: phrase.id,
        );
        for (final language in AppLanguage.values) {
          expect(dhikrMeaning(phrase.id, language.code), isNotEmpty);
        }
      }
      expect(dhikrMeaning('personal', 'en'), isEmpty);
    },
  );

  test(
    'legacy settings, favorites, custom edits, modes and pause survive local storage',
    () async {
      final p = await SharedPreferences.getInstance();
      final old = jsonDecode(PerpetualDhikr().encode(p, DateTime.now())) as Map;
      old.remove('library');
      old['personal'] = 'يا رب';
      old['ids'] = ['personal'];
      await p.setString(PerpetualDhikr.key, jsonEncode(old));
      final settings = PerpetualDhikr.read(p).putPhrase('سبحان ربي العظيم');
      expect(settings.pool.length, 2);
      expect(settings.widgetPersonal, isFalse);
      expect(settings.hidePersonal, isTrue);
      expect(settings.focus, isTrue);
      final id = settings.library.keys.last;
      final favorite = settings.copyWith(
        favorites: {id},
        pauseUntil: 9999,
        prayerQuiet: true,
      );
      final copy = favorite.putPhrase('يا حي يا قيوم', editId: id);
      await p.setString('prayer.city', 'Riyadh');
      final now = DateTime.utc(2026, 12, 17, 5);
      final raw = copy.copyWith(enabled: true).encode(p, now);
      expect((jsonDecode(raw)['prayers'] as List).length, greaterThan(1800));
      expect(nextDhikrMaghrib(p, now), isNotNull);
      await p.setString(PerpetualDhikr.key, raw);
      final saved = PerpetualDhikr.read(p);
      expect(saved.favorites.single, id);
      expect(saved.library[id], 'يا حي يا قيوم');
      expect(saved.pauseUntil, 9999);
      expect(saved.copyWith(enabled: false).pauseUntil, 0);
      expect(saved.removePhrase(id).favorites, isEmpty);
      expect(saved.preset(DhikrMode.friday).ids, contains('salawat'));
      expect(saved.preset(DhikrMode.frequent).interval, 30);
      expect(saved.preset(DhikrMode.gentle).interval, 180);
      expect(saved.preset(DhikrMode.daily).interval, 60);
    },
  );

  test('requires opt-in, valid timing and a nonempty pool', () async {
    final p = await SharedPreferences.getInstance();
    final s = PerpetualDhikr.read(p);
    expect(s.enabled, isFalse);
    expect(s.pool.length, 9);
    expect(
      s.pool.every(
        (e) => e.arabic.isNotEmpty && e.latin.isNotEmpty && e.note.isNotEmpty,
      ),
      isTrue,
    );
    expect(s.copyWith(start: s.end).valid, isFalse);
    expect(s.copyWith(interval: 14).valid, isFalse);
    expect(s.copyWith(interval: 1441).valid, isFalse);
    expect(s.copyWith(ids: {}).valid, isFalse);
    expect(s.copyWith(ids: {'personal'}).valid, isFalse);
    expect(s.copyWith(friday: true, ids: {'glory'}).friday, isFalse);
    await p.setString(PerpetualDhikr.key, '{"enabled":true}');
    expect(PerpetualDhikr.read(p).enabled, isFalse);
  });

  test(
    'personal-only overnight settings survive reload without a source attribution',
    () async {
      final p = await SharedPreferences.getInstance();
      final s = PerpetualDhikr(
        enabled: true,
        start: 1320,
        end: 420,
        interval: 47,
        ids: {'personal'},
        personal: 'يا رب',
        delivery: DhikrDelivery.silent,
      );
      await p.setString(PerpetualDhikr.key, s.encode(p, DateTime.now()));
      await p.reload();
      final copy = PerpetualDhikr.read(p);
      expect(copy.pool.single.arabic, 'يا رب');
      expect(copy.pool.single.note, isEmpty);
      expect(copy.start, 1320);
      expect(copy.end, 420);
      expect(copy.interval, 47);
      expect(copy.enabled, isTrue);
      expect(copy.delivery, DhikrDelivery.silent);
    },
  );

  test(
    'Friday follows both Maghribs, including early Friday in the prayer city',
    () async {
      final p = await SharedPreferences.getInstance();
      final now = DateTime.utc(2026, 12, 17, 22);
      expect(fridayWindows(p, now), isEmpty);
      await p.setString('prayer.city', 'Riyadh');
      await p.setString('prayer.method', 'dubai');
      final s = PerpetualDhikr(enabled: true, friday: true);
      final record = jsonDecode(s.encode(p, now));
      final windows = record['windows'] as List;
      expect(windows.length, 54);
      expect(windows.first, [
        for (final d in [17, 18])
          calculate(
            selectedPlace(p)!,
            DateTime.utc(2026, 12, d),
            false,
            method: prayerMethod(p),
          )!.maghrib.millisecondsSinceEpoch,
      ]);
      expect(
        fridayWindows(
          p,
          DateTime.fromMillisecondsSinceEpoch(windows.first[1]),
        ).first,
        windows[1],
      );
      expect(
        jsonDecode(s.copyWith(enabled: false).encode(p, now))['windows'],
        isEmpty,
      );
    },
  );

  const notifications = MethodChannel(
    'dexterous.com/flutter/local_notifications',
  );
  const timezone = MethodChannel('flutter_timezone');
  const dhikr = NotificationService.dhikrChannel;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  bool permission = true, allowed = true;
  final calls = <MethodCall>[];
  setUp(() {
    permission = allowed = true;
    calls.clear();
    messenger.setMockMethodCallHandler(timezone, (call) async => 'Asia/Riyadh');
    messenger.setMockMethodCallHandler(notifications, (call) async {
      calls.add(call);
      if (call.method == 'requestNotificationsPermission') return permission;
      if (call.method == 'initialize') return true;
      return null;
    });
    messenger.setMockMethodCallHandler(dhikr, (call) async {
      calls.add(call);
      if (call.method == 'today') return 3;
      if (call.method == 'add') return 4;
      if (call.method == 'status') {
        return {
          'at': DateTime.now()
              .add(const Duration(hours: 1))
              .millisecondsSinceEpoch,
          'id': 'glory',
        };
      }
      if (call.method == 'week') {
        return {
          '2026-12-16': {'glory': 5, 'praise': 2},
        };
      }
      return allowed;
    });
  });
  tearDown(() {
    for (final channel in [notifications, timezone, dhikr]) {
      messenger.setMockMethodCallHandler(channel, null);
    }
  });

  testWidgets(
    'quick sheet sends the exact id, defers one card and shows local weekly totals',
    (tester) async {
      final s = PerpetualDhikr();
      await tester.pumpWidget(
        AppLanguageScope(
          controller: AppLanguageController(),
          child: MaterialApp(home: Scaffold(body: DhikrWeek(s))),
        ),
      );
      final context = tester.element(find.byType(DhikrWeek));
      final phrase = s.pool.first;
      QuickDhikr.show(context, phrase, token: 123);
      await tester.pumpAndSettle();
      expect(find.text(phrase.arabic), findsOneWidget);
      await tester.tap(find.text('Recited +1'));
      await tester.pumpAndSettle();
      expect(calls.singleWhere((c) => c.method == 'add').arguments, {
        'id': phrase.id,
        'token': 123,
      });
      await tester.ensureVisible(find.text('Close'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      QuickDhikr.show(context, phrase, token: 124, later: true);
      await tester.pumpAndSettle();
      await tester.tap(find.text('30 minutes'));
      await tester.pumpAndSettle();
      expect(calls.singleWhere((c) => c.method == 'snooze').arguments, {
        'id': phrase.id,
        'token': 124,
        'minutes': 30,
      });
      await tester.tap(find.text('Weekly reflection'));
      await tester.pumpAndSettle();
      expect(find.text('7 recitations'), findsOneWidget);
      expect(
        find.text(s.pool.firstWhere((p) => p.id == 'glory').arabic),
        findsOneWidget,
      );
    },
  );

  testWidgets('focus follows the visible reader and clears after leaving', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: _Reading()));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    expect(calls.where((c) => c.method == 'reading').map((c) => c.arguments), [
      true,
      false,
    ]);
  });

  test(
    'Recitation is opt-in, follows the selected phrase and respects silent delivery',
    () async {
      final p = await SharedPreferences.getInstance();
      final original = PerpetualDhikr(enabled: true, ids: {'glory'});
      expect(original.recite, isFalse);
      final voice = original.copyWith(recite: true);
      await p.setString(PerpetualDhikr.key, voice.encode(p, DateTime.now()));
      expect(PerpetualDhikr.read(p).recite, isTrue);
      await NotificationService.instance.testDhikr(voice, 'glory');
      final test = calls.singleWhere((c) => c.method == 'test').arguments;
      expect(test['id'], 'glory');
      final plan = jsonDecode(test['plan']);
      expect(plan['cards'].single['id'], 'glory');
      expect(plan['recite'], true);
      for (final mode in [DhikrDelivery.silent, DhikrDelivery.vibration]) {
        final quiet = voice.copyWith(delivery: mode);
        expect(quiet.recite, isFalse);
        expect(quiet.copyWith(delivery: DhikrDelivery.banner).recite, isFalse);
        expect(quiet.copyWith(recite: true).delivery, DhikrDelivery.banner);
      }
      expect(voice.copyWith(recite: false).enabled, true);
      expect(voice.copyWith(recite: false).recite, isFalse);
    },
  );

  test('test card does not opt in or write a schedule', () async {
    final p = await SharedPreferences.getInstance();
    await NotificationService.instance.testDhikr(PerpetualDhikr(), 'glory');
    expect(calls.last.method, 'test');
    expect(calls.last.arguments['id'], 'glory');
    expect(p.containsKey(PerpetualDhikr.key), false);
  });

  test(
    'permission failure, channel configuration, silent restore, rollback and opt-out',
    () async {
      final service = NotificationService.instance;
      final p = await SharedPreferences.getInstance();
      final s = PerpetualDhikr(
        enabled: true,
        delivery: DhikrDelivery.vibration,
      );
      permission = false;
      await expectLater(service.changeDhikr(s), throwsStateError);
      expect(p.containsKey(PerpetualDhikr.key), isFalse);
      permission = true;
      await service.changeDhikr(s);
      final channel = calls
          .singleWhere((c) => c.method == 'createNotificationChannel')
          .arguments;
      expect(channel['playSound'], false);
      expect(channel['enableVibration'], true);
      expect(channel['id'], s.channel);
      calls.clear();
      await service.restore();
      expect(
        calls.any((c) => c.method == 'requestNotificationsPermission'),
        false,
      );
      expect(calls.last.arguments, false);
      allowed = false;
      await expectLater(
        service.changeDhikr(s.copyWith(interval: 30)),
        throwsStateError,
      );
      expect(PerpetualDhikr.read(p).interval, 60);
      allowed = true;
      permission = false;
      await service.changeDhikr(s.copyWith(enabled: false));
      expect(PerpetualDhikr.read(p).enabled, isFalse);
      expect(calls.last.method, 'sync');
    },
  );

  testWidgets('custom rotation before opt-in, empty pool guard and no city', (
    tester,
  ) async {
    final p = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      AppLanguageScope(
        controller: AppLanguageController(),
        child: MaterialApp(home: DhikrReminders(p, detail: true)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Next phrase'));
    await tester.pumpAndSettle();
    expect(find.text(everydayPhrases[1].arabic), findsOneWidget);
    final personal = find.text('Personal Dhikr');
    await tester.scrollUntilVisible(personal, 250);
    await tester.pumpAndSettle();
    final friday = find.widgetWithText(
      SwitchListTile,
      'More Salawat on Friday',
    );
    await tester.scrollUntilVisible(friday, 180);
    expect(tester.widget<SwitchListTile>(friday).onChanged, isNull);
    await tester.scrollUntilVisible(personal, -180);
    await tester.pumpAndSettle();
    await tester.tap(personal);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '  يا رب  ');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(PerpetualDhikr.read(p).personal, 'يا رب');
    final all = find.text('Rotate all authentic phrases');
    await tester.scrollUntilVisible(all, -200);
    await tester.pumpAndSettle();
    await tester.tap(all);
    await tester.pumpAndSettle();
    expect(PerpetualDhikr.read(p).pool.single.id, 'personal');
    final selected = find.widgetWithText(FilterChip, 'يا رب');
    await tester.scrollUntilVisible(selected, 200);
    await tester.pumpAndSettle();
    await tester.tap(selected);
    await tester.pumpAndSettle();
    expect(find.text('Keep at least one phrase selected.'), findsOneWidget);
    expect(PerpetualDhikr.read(p).enabled, isFalse);
    expect(
      calls.any((c) => c.method == 'requestNotificationsPermission'),
      isFalse,
    );
    await tester.pumpWidget(const SizedBox());
  });

  for (final dark in [false, true]) {
    testWidgets('Daily reminders controls, preview and tally, dark=$dark', (
      tester,
    ) async {
      final p = await SharedPreferences.getInstance();
      await p.setString('prayer.city', 'Riyadh');
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        AppLanguageScope(
          controller: AppLanguageController(),
          child: MaterialApp(
            theme: barakaTheme(dark: dark),
            home: const RemindersScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(String text) async {
        if (find.text(text).evaluate().isEmpty) {
          await tester.scrollUntilVisible(
            find.text(text),
            240,
            scrollable: find.byType(Scrollable).first,
          );
        }
        final item = find.text(text).first;
        await tester.ensureVisible(item);
        await tester.pumpAndSettle();
        await tester.tap(item);
        await tester.pumpAndSettle();
      }

      await tap('Phrases, timing & delivery');
      expect(find.textContaining('from reminders · 3'), findsOneWidget);
      expect(
        calls.any((c) => c.method == 'requestNotificationsPermission'),
        false,
      );
      await tap('Send reminders');
      expect(PerpetualDhikr.read(p).enabled, true, reason: calls.toString());
      await tap('Recite each Dhikr');
      expect(PerpetualDhikr.read(p).recite, isTrue);
      await tester.scrollUntilVisible(
        find.byType(DhikrStatus),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Next reminder'), findsOneWidget);
      await tap('Pause reminders');
      await tap('One hour');
      expect(
        PerpetualDhikr.read(p).pauseUntil,
        greaterThan(DateTime.now().millisecondsSinceEpoch),
      );
      await tap('Resume');
      expect(PerpetualDhikr.read(p).pauseUntil, 0);
      await tap('30 min');
      expect(PerpetualDhikr.read(p).interval, 30);
      await tap('Custom');
      await tester.enterText(find.byType(TextFormField), '47');
      await tap('Save');
      expect(PerpetualDhikr.read(p).interval, 47);
      await tap('Istighfar');
      expect(PerpetualDhikr.read(p).ids.contains('repent'), false);
      await tap('More Salawat on Friday');
      expect(PerpetualDhikr.read(p).friday, true);
      await tap('Silent lock-screen card');
      expect(PerpetualDhikr.read(p).delivery, DhikrDelivery.silent);
      expect(PerpetualDhikr.read(p).recite, isFalse);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tap('Perpetual Dhikr');
      expect(PerpetualDhikr.read(p).enabled, false);
      await tester.pumpWidget(const SizedBox());
    });
  }
}

class _Reading extends StatefulWidget {
  const _Reading();
  @override
  State<_Reading> createState() => _ReadingState();
}

class _ReadingState extends State<_Reading> with ReaderFocus<_Reading> {
  @override
  Widget build(BuildContext context) => const SizedBox();
}
