import 'package:baraka30/services/content_store.dart';
import 'screens/library_setup.dart';
import 'services/interface_text.dart';
import 'services/app_errors.dart';
import 'features/adhkar/perpetual.dart';
import 'features/adhkar/quick_dhikr.dart';
import 'package:flutter/foundation.dart';
import 'features/khatmah/text_reader.dart';
import 'dart:async';
import 'services/reading_privacy.dart';
import 'features/khatmah/store.dart';
import 'features/khatmah/plan.dart';
import 'features/khatmah/reminders.dart';
import 'features/library/reminders.dart';
import 'features/library/widgets.dart' show openLibraryPage;
import 'features/streak/alerts.dart';
import 'features/streak/store.dart';
import 'features/streak/widgets.dart';
import 'screens/library_search.dart';
import 'screens/word_study.dart';
import 'services/reading_archive.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'services/azan.dart';
import 'appearance.dart';
import 'screens/reminders_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens/setup_screen.dart';
import 'screens/azkar_screen.dart';
import 'features/adhkar/home.dart';
import 'screens/routine_settings.dart' show readChapter;
import 'screens/prayer_screen.dart';
import 'screens/more_screen.dart';
import 'package:flutter/material.dart';
import 'package:quran_flutter/quran_flutter.dart';
import 'screens/dhikr_screen.dart';
import 'screens/home_screen.dart';
import 'screens/planner_screen.dart';
import 'screens/quran_screen.dart';
import 'services/notification_service.dart';
import 'services/app_language.dart';
import 'services/interface_locale.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _start();
}

Future<void> _start({bool retry = false}) async {
  var startupLanguage = AppLanguage.english;
  var message =
      'Private storage could not be opened. Unlock your phone and try again. Keep the app installed to preserve your records.';
  try {
    if (compactEdition) {
      await ContentStore.initialize();
      AssetLoader.externalLoader = ContentStore.text;
    }
    PrivateStore.install();
    final prefs = await SharedPreferences.getInstance();
    // SharedPreferences updates its cache before a disk write completes.
    if (retry) await prefs.reload();
    startupLanguage = InterfaceLanguage.fromCode(
      prefs.getString(AppLanguageController.prefKey),
    );
    if (prefs.containsKey(ReadingArchive.pending)) {
      message =
          'Reading recovery could not finish. Free some storage and try again.';
      await ReadingArchive.recover(prefs);
    }

    message = 'Could not load your settings. Try again or reopen Baraka.';
    final firstLaunch = needsSetup(prefs);
    // Language selection and notification initialization can both save
    // preferences before the user has finished their first visit.
    if (firstLaunch && !prefs.containsKey(setupDoneKey)) {
      await prefs.setBool(setupDoneKey, false);
    }
    loadAppearance(prefs);
    final languageController = AppLanguageController();
    await languageController.load();

    message =
        'Could not load the reading library. Try again or check for an app update.';
    var limitedCities = false;
    await Future.wait([
      initializeDateFormatting(),
      Quran.initialize(),
      PrayerPlaces.load().catchError((Object _) {
        limitedCities = true;
      }),
    ]);

    ReadingSnapshots(prefs).start();
    void refreshDhikr() {
      if (!prefs.containsKey(PerpetualDhikr.key)) return;
      NotificationService.instance.refreshDhikr().catchError((Object _) {
        debugPrint('Dhikr reminder update failed');
      });
    }

    locationChanges.addListener(() {
      refreshDhikr();
      NotificationService.instance.renewPrayers().catchError((Object _) {
        NotificationService.instance.prayerUpdateFailed.value = true;
      });
      StreakStore(prefs).syncAlerts();
    });
    final app = BarakaApp(
      languageController: languageController,
      setupPrefs: firstLaunch ? prefs : null,
    );
    app.installErrorHandlers();
    runApp(app);
    if (limitedCities) {
      app._notify(
        startupLanguage.localize(
          'Only the built-in cities are available. Reopen Baraka to reload the city list.',
        ),
      );
    }
  } catch (error) {
    if (kDebugMode) debugPrint('Startup failed (${error.runtimeType})');
    runApp(
      MaterialApp(
        key: UniqueKey(),
        locale: Locale(startupLanguage.code),
        supportedLocales: [for (final l in AppLanguage.values) Locale(l.code)],
        localizationsDelegates: interfaceDelegates,
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: _StartupFailure(
                  startupLanguage.localize(message),
                  startupLanguage,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StartupFailure extends StatefulWidget {
  const _StartupFailure(this.message, this.language);
  final AppLanguage language;
  final String message;
  @override
  State<_StartupFailure> createState() => _StartupFailureState();
}

class _StartupFailureState extends State<_StartupFailure> {
  bool busy = false;
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(widget.message, textAlign: TextAlign.center),
      const SizedBox(height: 16),
      if (busy)
        const CircularProgressIndicator()
      else
        FilledButton.icon(
          onPressed: () {
            setState(() => busy = true);
            _start(retry: true);
          },
          icon: const Icon(Icons.refresh),
          label: Text(AppStrings(widget.language).retry()),
        ),
    ],
  );
}

class BarakaApp extends StatelessWidget {
  BarakaApp({super.key, required this.languageController, this.setupPrefs});
  final SharedPreferences? setupPrefs;

  final AppLanguageController languageController;

  final _messenger = GlobalKey<ScaffoldMessengerState>();
  final _pendingNotices = <String>{};

  void _notify(String message) {
    if (!_pendingNotices.add(message)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final messenger = _messenger.currentState;
      if (messenger == null) {
        _pendingNotices.remove(message);
        return;
      }
      messenger
          .showSnackBar(SnackBar(content: Text(message)))
          .closed
          .whenComplete(() => _pendingNotices.remove(message));
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  // Install once at the application entry point. Widget tests retain their
  // framework error handlers when mounting BarakaApp directly.
  void installErrorHandlers() {
    void report(Object error) =>
        _notify(AppProblem.from(error).message(languageController.language));

    final dispatcher = WidgetsBinding.instance.platformDispatcher;
    dispatcher.onError = (error, stack) {
      if (kDebugMode) {
        debugPrintStack(label: error.runtimeType.toString(), stackTrace: stack);
      }
      report(error);
      return true;
    };
    FlutterError.onError = (details) {
      if (kDebugMode) FlutterError.presentError(details);
      report(details.exception);
    };
    if (kReleaseMode) {
      ErrorWidget.builder = (_) => ErrorWidget(
        AppProblem.unexpected.message(languageController.language),
      );
    }
  }

  final ValueNotifier<int> _roundsGoalNotifier = ValueNotifier<int>(1);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        appearance,
        arabicScript,
        readingScale,
        languageController,
      ]),
      builder: (context, _) {
        final mode = appearance.value;
        return AppLanguageScope(
          controller: languageController,
          child: MaterialApp(
            scaffoldMessengerKey: _messenger,
            locale: Locale(languageController.language.code),
            supportedLocales: [
              for (final l in AppLanguage.values) Locale(l.code),
            ],
            localizationsDelegates: interfaceDelegates,
            title: AppStrings.forLanguage(
              languageController.language,
            ).appTitle(),
            debugShowCheckedModeBanner: false,
            themeMode: mode == Appearance.system
                ? ThemeMode.system
                : mode == Appearance.light ||
                      mode == Appearance.emerald ||
                      mode == Appearance.gold ||
                      mode == Appearance.sepia
                ? ThemeMode.light
                : ThemeMode.dark,
            theme: barakaTheme(palette: mode),
            builder: (context, child) => ValueListenableBuilder(
              valueListenable: easyRead,
              builder: (context, enabled, _) {
                final media = MediaQuery.of(context);
                final content = Directionality(
                  textDirection:
                      AppLanguageScope.of(context).language ==
                          AppLanguage.arabic
                      ? TextDirection.rtl
                      : TextDirection.ltr,
                  child: child!,
                );
                if (!enabled && readingScale.value == 1) return content;
                return MediaQuery(
                  data: media.copyWith(
                    textScaler: TextScaler.linear(
                      (media.textScaler.scale(16) / 16 * readingScale.value)
                          .clamp(enabled ? 1.25 : 0.1, double.infinity),
                    ),
                    disableAnimations: enabled || media.disableAnimations,
                  ),
                  child: content,
                );
              },
            ),
            darkTheme: barakaTheme(dark: true, black: mode == Appearance.black),
            home: AppShell(
              roundsGoalNotifier: _roundsGoalNotifier,
              setupPrefs: setupPrefs,
            ),
            routes: {
              '/assistant': (_) => const LibrarySearch(assistant: true),
              '/lesson': (_) => const WordStudy(),
              '/reminders': (_) => const RemindersScreen(),
              '/azkar': (_) => const AdhkarHomeScreen(),
              '/dhikr': (_) => const DhikrScreen(),
              '/quran': (_) => const QuranScreen(),
              '/planner': (_) =>
                  PlannerScreen(roundsGoalNotifier: _roundsGoalNotifier),
            },
          ),
        );
      },
    );
  }
}

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.roundsGoalNotifier,
    this.setupPrefs,
  });
  final SharedPreferences? setupPrefs;

  final ValueNotifier<int> roundsGoalNotifier;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  Timer? _rollover;
  int? _planPage;
  ReaderTool? _readerTool;
  DateTime? _refreshed;

  Future<void> _refreshPlan() async {
    _rollover?.cancel();
    final now = DateTime.now();
    _rollover = Timer(
      DateTime(now.year, now.month, now.day + 1).difference(now),
      _refreshPlan,
    );
    if (showSetup) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (mounted) await KhatmahStore(prefs).refresh();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              words(
                context,
                'Could not refresh the reading plan. Check available storage.',
                'የንባብ ዕቅዱን ማደስ አልተቻለም። ነፃ ቦታ ያረጋግጡ።',
              ),
            ),
            action: SnackBarAction(
              label: AppStrings.of(context).retry(),
              onPressed: _refreshPlan,
            ),
          ),
        );
      }
    }
    await _refreshStreak();
  }

  StreakStore? _streak;

  /// Independent of the reading plan. A problem here never blocks it.
  Future<void> _refreshStreak() async {
    if (showSetup) return;
    try {
      final store = StreakStore(await SharedPreferences.getInstance());
      if (!mounted) return;
      if (_streak == null) {
        _streak = store;
        store.moment.addListener(_showStreakMoment);
      }
      store.start();
      await store.refresh();
    } catch (_) {
      // Home shows the unsaved state and offers a retry.
      debugPrint('Streak refresh failed');
    }
  }

  void _showStreakMoment() {
    final moment = _streak?.moment.value;
    if (moment == null || !mounted) return;
    _streak!.moment.value = null;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          streakMessage(AppLanguageScope.of(context).language, moment),
        ),
      ),
    );
  }

  void _openNotification() {
    final service = NotificationService.instance;
    final tap = service.tap.value;
    if (tap == null || !mounted || showSetup) return;
    service.tap.value = null;
    if (LibraryReminders.areaOf(tap.payload) case final area?) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      openLibraryPage<void>(context, LibraryResume(area));
      return;
    }
    if (tap.payload != StreakAlerts.payload) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    switch (tap.action) {
      case 'quran':
        _openFromHome(1);
      case 'adhkar':
        _openFromHome(3);
      default:
        _openFromHome(0);
        openStreak(context, openTab: _openFromHome);
    }
  }

  Future<void> _resumePlan() async {
    final store = KhatmahStore(await SharedPreferences.getInstance());
    if (!mounted || showSetup) return;
    final next = store.plan.next;
    Navigator.of(context).popUntil((route) => route.isFirst);
    if (next == null) {
      Navigator.pushNamed(context, '/planner');
      return;
    }
    if (store.paused) {
      Navigator.pushNamed(context, '/planner');
      return;
    }
    if ((store.prefs.getString('reader.layout') ?? 'madani') != 'madani') {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              TextReader(store, KhatmahPlan.number(store.plan.resumeId)),
        ),
      );
      return;
    }
    setState(() {
      _index = 1;
      _readerTool = null;
      _planPage = KhatmahPlan.number(store.plan.resumeId);
      _resumeToken++;
    });
  }

  Future<void> _checkPlanLaunch() async {
    try {
      if (await khatmahChannel.invokeMethod<bool>('launch') == true &&
          mounted) {
        await _resumePlan();
      }
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }

  AppLanguage? _currentLanguage;
  bool _refreshAgain = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = AppLanguageScope.of(context).language;
    final previous = _currentLanguage;
    _currentLanguage = next;
    if (previous != null && previous != next) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).clearSnackBars();
        if (_updating) {
          _refreshAgain = true;
        } else {
          _renew();
        }
      });
    }
  }

  bool _updating = false;
  Future<void> _renew() async {
    if (_updating) return;
    _updating = true;
    try {
      final service = NotificationService.instance;
      final prefs = await SharedPreferences.getInstance();
      final daily =
          prefs.containsKey('listen.reminder') ||
          prefs.containsKey(PerpetualDhikr.key) ||
          NotificationService.keys.any(prefs.containsKey) ||
          prefs.getKeys().any((key) => key.startsWith('worship.time.'));
      var restored = !daily;
      try {
        await service.initialize();
        try {
          await service.upgradeDhikr(prefs);
        } catch (_) {
          // A blocked Dhikr channel must not prevent prayer renewal.
        }
        if (daily) {
          try {
            await service.restore();
            restored = true;
          } catch (_) {
            // Prayer alerts can still be scheduled independently.
          }
        }
        try {
          await service.renewPrayers();
        } finally {
          // Reading reminders do not depend on prayer times.
          try {
            await LibraryReminders.sync(prefs);
          } catch (_) {
            // They are optional, and are tried again on resume.
            debugPrint('Library reminder update failed');
          }
        }
        if (restored) _refreshed = DateTime.now();
      } finally {
        if (mounted && !restored) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                words(
                  context,
                  'Some daily reminders may not arrive. Check notification access and try again.',
                  'አንዳንድ ዕለታዊ ማሳሰቢያዎች ላይደርሱ ይችላሉ። የማሳወቂያ ፈቃዱን ያረጋግጡ።',
                ),
              ),
              action: SnackBarAction(
                label: AppStrings.of(context).retry(),
                onPressed: _renew,
              ),
            ),
          );
        }
      }
    } catch (_) {
      NotificationService.instance.prayerUpdateFailed.value = true;
    } finally {
      _updating = false;
      _streak?.syncAlerts();
      if (_refreshAgain && mounted) {
        _refreshAgain = false;
        _renew();
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshPlan();
    if (state == AppLifecycleState.resumed &&
        (_refreshed == null ||
            DateTime.now().difference(_refreshed!).abs() >=
                const Duration(hours: 6))) {
      _renew();
    } else if (state == AppLifecycleState.resumed && !_updating) {
      // The user may have returned from Android notification settings.
      final service = NotificationService.instance;
      SharedPreferences.getInstance()
          .then((p) async {
            if (p.containsKey(PerpetualDhikr.key)) {
              await service.refreshDhikr();
            } else {
              await service.upgradeDhikr(p);
            }
          })
          .catchError((Object _) {
            debugPrint('Dhikr reminder update failed');
          });
    }
  }

  int _index = 0;
  int _resumeToken = 0;
  Future<void> offerLibrary() async {
    if (!compactEdition || showSetup) return;
    final prefs = await SharedPreferences.getInstance();
    if (!mounted ||
        prefs.getBool('library.offered') == true ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    await prefs.setBool('library.offered', true);
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const LibrarySetup()),
    );
  }

  late bool showSetup = widget.setupPrefs != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    NotificationService.instance.tap.addListener(_openNotification);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _renew();
        offerLibrary();
        _refreshPlan();
        _openNotification();
        for (final launch in [
          NotificationService.instance.readLaunchTap(),
          StreakAlerts.connect(),
        ]) {
          launch.catchError((Object _) {
            debugPrint('Notification launch unavailable');
          });
        }
        if (AzanDevice.supported) _checkPlanLaunch();
        if (NotificationService.supportsDhikr) QuickDhikr.connect(context);
      }
    });
    if (AzanDevice.supported) {
      khatmahChannel.setMethodCallHandler((call) async {
        if (call.method == 'resume') await _resumePlan();
      });
      AzanDevice.widgetChannel.setMethodCallHandler((call) async {
        if (call.method == 'open') _widgetPage(call.arguments);
      });
      _launchWidget();
    }
  }

  Future<void> _launchWidget() async {
    try {
      _widgetPage(await AzanDevice.widgetChannel.invokeMethod<int>('launch'));
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }

  Future<void> _launchAdhkar(int chapter) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (mounted && !showSetup && _index == 3) {
        await readChapter(context, prefs, chapter);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              interfaceText(context, 'Open the chapter from Adhkar.'),
            ),
          ),
        );
      }
    }
  }

  void _widgetPage(Object? index) {
    if (!mounted || showSetup || index is! int) return;
    if (const {28, 133, 134}.contains(index)) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      setState(() {
        _index = 3;
        _planPage = null;
        _readerTool = null;
      });
      _launchAdhkar(index);
      return;
    }
    if (index < 1 || index > 3) {
      return;
    }
    Navigator.of(context).popUntil((route) => route.isFirst);
    setState(() {
      _readerTool = null;
      _index = index;
      _planPage = null;
      if (index == 1) _resumeToken++;
    });
  }

  @override
  void dispose() {
    _rollover?.cancel();
    _streak?.moment.removeListener(_showStreakMoment);
    NotificationService.instance.tap.removeListener(_openNotification);
    StreakAlerts.disconnect();
    khatmahChannel.setMethodCallHandler(null);
    if (NotificationService.supportsDhikr) {
      NotificationService.dhikrChannel.setMethodCallHandler(null);
    }
    WidgetsBinding.instance.removeObserver(this);
    if (AzanDevice.supported) {
      AzanDevice.widgetChannel.setMethodCallHandler(null);
    }
    super.dispose();
  }

  void _openFromHome(int tab, {ReaderTool? tool}) {
    setState(() {
      _index = tab;
      _planPage = null;
      _readerTool = tool;
      if (tab == 1) _resumeToken++;
    });
  }

  List<Widget> _screens(Widget navigation) => [
    HomeScreen(
      roundsGoalListenable: widget.roundsGoalNotifier,
      openTab: _openFromHome,
      openReader: (tool) => _openFromHome(1, tool: tool),
    ),
    QuranScreen(
      tool: _readerTool,
      resumeToken: _resumeToken,
      planPage: _planPage,
      active: _index == 1,
      navigation: _index == 1 ? navigation : null,
    ),
    PrayerScreen(active: _index == 2),
    const AdhkarHomeScreen(),
    const MoreScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    if (showSetup) {
      return SetupScreen(
        prefs: widget.setupPrefs!,
        showTour: true,
        onFinished: () {
          setState(() => showSetup = false);
          offerLibrary();
          _refreshPlan();
          _openNotification();
        },
      );
    }
    final strings = AppStrings.of(context);
    final navigation = NavigationBar(
      elevation: 0,
      selectedIndex: _index,
      onDestinationSelected: (value) {
        setState(() {
          _index = value;
        });
      },
      destinations: [
        NavigationDestination(
          icon: const Icon(Icons.home_outlined),
          selectedIcon: const Icon(Icons.home_rounded),
          label: strings.navHome(),
        ),
        NavigationDestination(
          icon: const Icon(Icons.menu_book_outlined),
          label: strings.navQuran(),
        ),
        NavigationDestination(
          icon: const Icon(Icons.mosque_outlined),
          label: words(context, 'Prayer', 'ሰላት'),
        ),
        NavigationDestination(
          icon: const Icon(Icons.wb_twilight_outlined),
          label: words(context, 'Azkar', 'አዝካር'),
        ),
        NavigationDestination(
          icon: const Icon(Icons.more_horiz),
          label: words(context, 'More', 'ተጨማሪ'),
        ),
      ],
    );
    return Scaffold(
      body: IndexedStack(index: _index, children: _screens(navigation)),
      bottomNavigationBar: _index == 1 ? null : navigation,
    );
  }
}
