import 'package:baraka30/services/interface_text.dart';
import '../services/app_errors.dart';
import '../widgets/recovery.dart';
import '../features/khatmah/journey.dart';
import '../features/khatmah/text_reader.dart';
import '../services/listening.dart';
import '../services/recitation_downloads.dart';
import 'listening_screen.dart';
import 'word_study.dart';
import 'recitation_downloads_screen.dart';
import 'package:flutter/services.dart';
import '../widgets/reader_overlay.dart';
import '../services/resource_manifest.dart';
import 'passage_screen.dart';
import 'focus_reader.dart';
import 'verse_navigation.dart';

import 'page_map.dart';
import 'study_screen.dart';
import 'azkar_screen.dart';
import '../services/translation_review.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import '../features/adhkar/reader_focus.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quran_flutter/quran_flutter.dart';
import '../widgets/madani_page.dart';
import '../widgets/word_follower.dart';
import '../services/app_language.dart';
import '../services/offline_quran_service.dart';
import '../features/khatmah/dwell.dart';
import '../features/khatmah/plan.dart';
import '../features/khatmah/store.dart';
import 'downloads_screen.dart';

enum ReaderTool {
  listen,
  study,
  lookup,
  map,
  bookmark,
  translation,
  ayah,
  options,
}

class QuranScreen extends StatefulWidget {
  final ReaderTool? tool;
  final int resumeToken;
  final int? planPage;

  /// Surah, first verse and last verse of a citation opened from a book. The
  /// reader's own Quran place and progress stay as they are until they choose
  /// to start reading here.
  final (int, int, int)? citation;

  /// Off when the verses were opened from a list rather than a book.
  final bool fromBook;
  final bool active;
  final Widget? navigation;
  final AudioPlayer Function()? createPlayer;
  final OfflineQuranService Function()? createService;
  const QuranScreen({
    super.key,
    this.resumeToken = 0,
    this.tool,
    this.planPage,
    this.citation,
    this.fromBook = true,
    this.active = true,
    this.navigation,
    this.createPlayer,
    this.createService,
  });

  @override
  State<QuranScreen> createState() => _QuranScreenState();
}

class _QuranScreenState extends State<QuranScreen>
    with RecoverableLoad, ReaderFocus<QuranScreen> {
  @override
  bool get readingActive => widget.active;
  static const String _highlightedVersesKey = 'quran_highlighted_verses';
  static const String _audioHintSeenPrefKey = 'quran_audio_hint_seen';

  late PageController _pageController;
  final _readerScaffold = GlobalKey<ScaffoldState>();
  int _currentPage = 1;
  String? _lookupVerse;
  bool _intentional = false;
  late bool _visiting = widget.citation != null;
  late final Set<String> _cited = {
    if (widget.citation case (final surah, final from, final to))
      for (int verse = from; verse <= to; verse++) '$surah:$verse',
  };
  bool get _browsing =>
      _visiting ||
      !_intentional && (_returnReadingPage != null || _lookupVerse != null);
  bool get _audioActive => audio.playing || audio.busy || audio.waiting;
  void _startReading() {
    setState(() {
      _intentional = true;
      _visiting = false;
      _returnReadingPage = null;
      _lookupVerse = null;
      _suppressed = null;
    });
    _prefs.setInt('quran_current_page', _currentPage);
  }

  int get _readingPage =>
      (_prefs.getInt('quran_current_page') ?? 1).clamp(1, 604);

  int _bookmarkedPage = -1;
  late SharedPreferences _prefs;
  bool _isLoading = true;
  QuranLanguage _selectedTranslationLanguage = QuranLanguage.english;
  List<Surah> _surahList = [];
  KhatmahStore? _store;
  KhatmahPlan get _plan => _store!.plan;
  bool _drawerOpen = false;
  int? _suppressed, _visit;
  int get _visitId => _visit ?? _plan.idFor(_currentPage);
  void _changed() {
    if (!mounted || _isLoading) return;
    setState(() {
      if (!_plan.pages.containsKey(_visit)) _visit = _plan.idFor(_currentPage);
    });
  }

  int? _returnReadingPage;
  int? _programmaticTargetPage;
  late final AudioPlayer _audioPlayer =
      widget.createPlayer?.call() ?? AudioPlayer();
  Listening? _session;
  Listening get audio => _session!;
  String? get _playingVerseKey =>
      _session?.current == null ? null : reference(audio.current!);
  bool get _isContinuousPlaybackActive => audio.continuous;
  void _refreshAudio() {
    if (mounted) setState(() {});
  }

  Future<void> _listen((int, int) v) async {
    audio.syncReciter();
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ListeningScreen(audio, v, _currentPage),
      ),
    );
  }

  Future<void> _follow((int, int) v) =>
      _syncPageToPlayingVerse(surahNumber: v.$1, verseNumber: v.$2);
  final Set<String> _highlightedVerses = <String>{};
  late final OfflineQuranService _offlineService;
  final Map<int, Map<int, String>> _offlineTranslationCache = {};
  String _offlineTranslationKey = OfflineQuranService.defaultTranslationKey;
  String get _offlineReciterKey => audio.edition;
  bool _useDownloadedTranslations = false;
  bool _showAudioHint = true;

  @override
  void initState() {
    super.initState();
    _offlineService = widget.createService?.call() ?? OfflineQuranService();
    loadSafely(_initData);
  }

  @override
  void didUpdateWidget(QuranScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.resumeToken != widget.resumeToken && !_isLoading) {
      _launchTool();
    }
  }

  void _launchTool() {
    final tool = widget.tool;
    final token = widget.resumeToken;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.active || token != widget.resumeToken) return;
      switch (tool) {
        case ReaderTool.listen:
          _openPlayer();
        case ReaderTool.study:
          _openStudy();
        case ReaderTool.lookup:
          _showPageSearchDialog();
        case ReaderTool.map:
          _openMap();
        case ReaderTool.bookmark:
          _jumpToBookmark();
        case ReaderTool.translation:
          _showTranslationLanguagePicker();
        case ReaderTool.options:
          _readerOptions();
        case ReaderTool.ayah:
          _pickAyah();
        case null:
          if (widget.planPage != null) {
            _returnReadingPage = null;
            _lookupVerse = null;
            _jumpToPage(widget.planPage!);
            _prefs.setInt('quran_current_page', widget.planPage!);
          } else {
            _jumpToReadingPage();
          }
      }
    });
  }

  Future<void> _openPlayer() {
    final first = Quran.getSurahVersesInPageAsList(_currentPage).first;
    return _listen(
      audio.current ??
          audio.last ??
          (first.surahNumber, first.verses.keys.first),
    );
  }

  Future<void> _readerOptions() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReaderOptions(_store!, page: _currentPage),
      ),
    );
  }

  Future<void> _listenFromStudy((int, int) ref) async {
    audio.syncReciter();
    await audio.begin(ref, onward: false);
    if (mounted && audio.current == ref) await _listen(ref);
  }

  Future<void> _openStudy() async {
    final page = await Navigator.push<int>(
      context,
      MaterialPageRoute(
        builder: (_) => StudyScreen(
          listen: _listenFromStudy,
          citation: widget.citation != null,
        ),
      ),
    );
    if (mounted && page != null) {
      _jumpToPage(page, captureReadingPage: true);
    }
  }

  @override
  void dispose() {
    _store?.removeListener(_changed);
    if (!_isLoading) _pageController.dispose();
    _session?.dispose();
    _audioPlayer.dispose();
    _offlineService.close();
    super.dispose();
  }

  Future<void> _initData() async {
    _prefs = await SharedPreferences.getInstance();

    if (!mounted) return;
    _session ??= Listening(_audioPlayer, _offlineService, _prefs, _follow, (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_audioFailure(AppStrings.of(context), e))),
        );
      }
    })..addListener(_refreshAudio);
    if (widget.createService == null) {
      unawaited(RecitationDownloads.shared.restore(_prefs));
    }
    _surahList = Quran.getSurahAsList();
    _currentPage = _readingPage;
    _bookmarkedPage = _prefs.getInt('quran_bookmark') ?? -1;
    _showAudioHint = !(_prefs.getBool(_audioHintSeenPrefKey) ?? false);
    final savedLanguage = _getSavedTranslationLanguage();
    try {
      await Quran.loadTranslation(savedLanguage);
      _selectedTranslationLanguage = savedLanguage;
    } catch (_) {
      _selectedTranslationLanguage = QuranLanguage.english;
    }
    if (!mounted) return;
    _loadHighlightedVerses();
    await _loadDownloadPrefs();

    if (!mounted) return;
    _store ??= KhatmahStore(_prefs)..addListener(_changed);
    _visit = _plan.idFor(_currentPage);
    if (widget.planPage != null) {
      _currentPage = widget.planPage!;
      _visit = _plan.idFor(_currentPage);
      _prefs.setInt('quran_current_page', _currentPage);
    } else if (widget.citation case (final surah, final from, _)) {
      _currentPage = Quran.getPageNumber(surahNumber: surah, verseNumber: from);
      _visit = _plan.idFor(_currentPage);
      _lookupVerse = '$surah:$from';
    }
    _pageController = PageController(
      initialPage: _pageIndexForNumber(_currentPage),
    );
    _prefetchOfflineTranslationsForPage(_currentPage);
    setState(() => _isLoading = false);
    if (widget.tool != null && widget.active) _launchTool();
  }

  Future<void> _loadDownloadPrefs() async {
    _offlineTranslationKey =
        _prefs.getString(DownloadsScreen.translationKeyPref) ??
        OfflineQuranService.defaultTranslationKey;
    final selected = audio.validEdition(
      _prefs.getString(DownloadsScreen.reciterKeyPref),
    );
    if (audio.current == null) audio.edition = selected;
    _useDownloadedTranslations =
        _prefs.getBool(DownloadsScreen.useDownloadedTranslationPref) == true &&
        OfflineQuranService.translationOptions.any(
          (t) => t.key == _offlineTranslationKey,
        ) &&
        approvedDigests.keys.any(
          (id) =>
              id.startsWith('translation/$_offlineTranslationKey/') &&
              resourceAvailable(id),
        );
  }

  Future<void> _reloadDownloadPrefs() async {
    await _loadDownloadPrefs();
    _offlineTranslationCache.clear();
    _prefetchOfflineTranslationsForPage(_currentPage);
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _prefetchOfflineTranslationsForPage(int pageNum) async {
    if (!_useDownloadedTranslations) {
      return;
    }
    final dynamic pageData = Quran.getSurahVersesInPageAsList(pageNum);
    if (pageData == null) {
      return;
    }

    final Set<int> surahNumbers = {};
    for (final surahInPage in pageData) {
      final surahNumber = surahInPage!.surahNumber! as int;
      surahNumbers.add(surahNumber);
    }

    for (final surahNumber in surahNumbers) {
      if (_offlineTranslationCache.containsKey(surahNumber)) {
        continue;
      }
      final requestedKey = _offlineTranslationKey;
      final map = await _offlineService.loadTranslationMap(
        key: requestedKey,
        surah: surahNumber,
      );
      if (requestedKey != _offlineTranslationKey || !mounted) return;
      if (map.isNotEmpty) {
        _offlineTranslationCache[surahNumber] = map;
      }
    }

    if (mounted) {
      setState(() {});
    }
  }

  void _onPageChanged(int pageIndex) {
    int pageNum = _pageNumberForIndex(pageIndex);
    final target = _programmaticTargetPage;
    _intentional = false;
    if (target != null && pageNum == target) {
      _programmaticTargetPage = null;
    }
    setState(() {
      _currentPage = pageNum;
      _visit = _plan.idFor(pageNum);
      _suppressed = null;
      if (target == null) {
        if (audio.current != null) audio.browsing = true;
        _lookupVerse = null;
      }
      if (pageNum == _returnReadingPage) {
        _returnReadingPage = null;
      }
    });
    if (target == null && _returnReadingPage == null && !_visiting) {
      _prefs.setInt('quran_current_page', pageNum);
    }
    _prefetchOfflineTranslationsForPage(pageNum);
  }

  Future<void> _manual(String action) async {
    final id = _visitId;
    final undo = action == 'unmark';
    final through = action == 'through';
    if (through) {
      final n = _plan.unread.takeWhile((p) => p <= id).length;
      if (n == 0) return;
      final yes = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(
            words(
              ctx,
              interfaceText(context, "Mark {v0} pages as read?", [n]),
              '$n ገጾችን እንደተነበቡ ይመዝገቡ?',
            ),
          ),
          content: Text(
            words(
              ctx,
              interfaceText(
                context,
                "Only missing pages through page {v0} will count for today.",
                [_currentPage],
              ),
              'እስከ ገጽ $_currentPage ያልተነበቡ ገጾች ብቻ ለዛሬ ይመዘገባሉ።',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(MaterialLocalizations.of(ctx).okButtonLabel),
            ),
          ],
        ),
      );
      if (!mounted || yes != true) return;
    }
    setState(() {
      _suppressed = undo ? id : null;
      _visit = id;
    });
    try {
      final saved = await _store!.mark(id, through: through, undo: undo);
      if (mounted && saved) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 2),
              content: Text(
                undo
                    ? words(context, 'Page unmarked', 'ምልክቱ ተወግዷል')
                    : words(context, 'Page recorded', 'ገጹ ተመዝግቧል'),
              ),
            ),
          );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              interfaceText(context, "Could not save progress. Try again."),
            ),
          ),
        );
      }
    }
  }

  QuranLanguage _getSavedTranslationLanguage() {
    final savedName = _prefs.getString('quran_translation_language');
    if (savedName == null || savedName.isEmpty) {
      return QuranLanguage.english;
    }

    for (final language in QuranLanguage.values) {
      if (language.name == savedName) {
        return language;
      }
    }

    return QuranLanguage.english;
  }

  Future<void> _setTranslationLanguage(QuranLanguage language) async {
    if (_selectedTranslationLanguage == language) {
      return;
    }

    try {
      await Quran.loadTranslation(language);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppStrings.of(context).t('meaning_unavailable')),
          ),
        );
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _selectedTranslationLanguage = language;
    });
    await _prefs.setString('quran_translation_language', language.name);
  }

  String _getTranslationText({
    required int surahNumber,
    required int verseNumber,
  }) {
    if (_useDownloadedTranslations) {
      final surahMap = _offlineTranslationCache[surahNumber];
      final offline = surahMap?[verseNumber];
      return offline ?? AppStrings.of(context).t('meaning_unavailable');
    }
    return bundledMeaning(
          _selectedTranslationLanguage,
          surahNumber,
          verseNumber,
        ) ??
        AppStrings.of(context).t('meaning_unavailable');
  }

  Future<void> _showTranslationLanguagePicker() async {
    final selected = await showModalBottomSheet<QuranLanguage>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: ListView.builder(
            itemCount: QuranLanguage.values.length,
            itemBuilder: (context, index) {
              final language = QuranLanguage.values[index];
              final isSelected = language == _selectedTranslationLanguage;
              return ListTile(
                title: Text(language.value),
                trailing: isSelected
                    ? Icon(
                        Icons.check_circle,
                        color: Theme.of(context).colorScheme.primary,
                      )
                    : null,
                onTap: () => Navigator.pop(context, language),
              );
            },
          ),
        );
      },
    );

    if (selected != null) {
      await _setTranslationLanguage(selected);
    }
  }

  String _verseKey(int surahNumber, int verseNumber) {
    return '$surahNumber:$verseNumber';
  }

  void _loadHighlightedVerses() {
    final saved = _prefs.getStringList(_highlightedVersesKey) ?? <String>[];
    _highlightedVerses
      ..clear()
      ..addAll(saved);
  }

  Future<void> _saveHighlightedVerses() async {
    await _prefs.setStringList(
      _highlightedVersesKey,
      _highlightedVerses.toList(),
    );
  }

  Future<void> _openVerseActions(String key) async {
    final (surah, verse) = _parseVerseKey(key)!;
    await _showVerseQuickActions(
      surahNumber: surah,
      verseNumber: verse,
      arabicText: Quran.getVerse(surahNumber: surah, verseNumber: verse).text,
    );
  }

  Future<void> _toggleVerseAudio({
    required int surahNumber,
    required int verseNumber,
  }) async {
    if (audio.current == (surahNumber, verseNumber)) {
      await audio.stop();
      return;
    }
    audio.syncReciter();
    await audio.begin((surahNumber, verseNumber), onward: false);
    if (mounted) await _markAudioHintSeenOnce();
  }

  Future<void> _startContinuousPlayback({
    required int surahNumber,
    required int verseNumber,
  }) async {
    audio.syncReciter();
    await audio.begin((surahNumber, verseNumber));
    if (mounted) await _markAudioHintSeenOnce();
  }

  Future<void> _stopContinuousPlayback() => audio.stop();
  String _audioFailure(AppStrings strings, Object error) {
    if (!OfflineQuranService.hasRecitations) {
      return words(
        context,
        'Recitation is unavailable until the audio is reviewed.',
        'ድምፁ ማረጋገጫ እስኪያገኝ ድረስ አይገኝም።',
      );
    }
    if (error is FormatException) {
      return words(
        context,
        'This recording could not be verified.',
        'ይህ የድምፅ ቅጂ አልተረጋገጠም።',
      );
    }
    if (error is PlatformException) {
      return strings.couldNotPlayVerse();
    }
    return words(
      context,
      'Could not load the recitation. Check your connection and try again.',
      'ድምፁን መጫን አልተቻለም። የበይነመረብ ግንኙነትዎን ያረጋግጡና ደግመው ይሞክሩ።',
    );
  }

  Future<void> _syncPageToPlayingVerse({
    required int surahNumber,
    required int verseNumber,
  }) async {
    if (!mounted ||
        !_pageController.hasClients ||
        _pageController.positions.length != 1) {
      return;
    }

    final targetPage = Quran.getPageNumber(
      surahNumber: surahNumber,
      verseNumber: verseNumber,
    );

    if (targetPage == _currentPage) {
      return;
    }

    _intentional = false;
    _returnReadingPage ??= _readingPage;
    _lookupVerse = null;
    final targetIndex = _pageIndexForNumber(targetPage);
    final currentIndex =
        _pageController.page?.round() ?? _pageIndexForNumber(_currentPage);
    final distance = (currentIndex - targetIndex).abs();
    final durationMs = (180 + (distance * 10)).clamp(180, 900);
    _programmaticTargetPage = targetPage;

    if (distance > 1 ||
        !widget.active ||
        !TickerMode.of(context) ||
        ModalRoute.of(context)?.isCurrent != true ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed ||
        MediaQuery.disableAnimationsOf(context)) {
      _pageController.jumpToPage(targetIndex);
      return;
    }
    await _pageController.animateToPage(
      targetIndex,
      duration: Duration(milliseconds: durationMs),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _markAudioHintSeenOnce() async {
    if (!_showAudioHint) {
      return;
    }

    await _prefs.setBool(_audioHintSeenPrefKey, true);
    if (mounted) {
      setState(() => _showAudioHint = false);
    }
  }

  (int, int)? _parseVerseKey(String key) {
    final parts = key.split(':');
    if (parts.length != 2) {
      return null;
    }

    final surah = int.tryParse(parts[0]);
    final verse = int.tryParse(parts[1]);
    if (surah == null || verse == null) {
      return null;
    }

    return (surah, verse);
  }

  Future<void> _toggleVerseHighlight({
    required int surahNumber,
    required int verseNumber,
  }) async {
    final key = _verseKey(surahNumber, verseNumber);
    setState(() {
      if (_highlightedVerses.contains(key)) {
        _highlightedVerses.remove(key);
      } else {
        _highlightedVerses.add(key);
      }
    });
    try {
      await _saveHighlightedVerses();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        if (!_highlightedVerses.remove(key)) _highlightedVerses.add(key);
      });
      showProblem(context, AppProblem.storage);
    }
  }

  Future<void> _showVerseTranslation({
    required int surahNumber,
    required int verseNumber,
    required String arabicText,
  }) async {
    final translation = _getTranslationText(
      surahNumber: surahNumber,
      verseNumber: verseNumber,
    );

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) {
        final maxHeight = MediaQuery.sizeOf(context).height * 0.85;
        return SafeArea(
          child: Container(
            color: Theme.of(context).colorScheme.surfaceContainerLow,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxHeight),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      interfaceText(context, "Surah {v0} • Ayah {v1}", [
                        surahNumber,
                        verseNumber,
                      ]),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      arabicText,
                      textAlign: TextAlign.right,
                      textDirection: TextDirection.rtl,
                      softWrap: true,
                      style: const TextStyle(
                        fontFamily: 'Uthmanic',
                        fontSize: 26,
                        height: 1.8,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _useDownloadedTranslations
                          ? OfflineQuranService.translationOptions
                                .firstWhere(
                                  (item) => item.key == _offlineTranslationKey,
                                )
                                .label
                          : _selectedTranslationLanguage.value,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    Text(
                      translation,
                      softWrap: true,
                      style: const TextStyle(
                        fontSize: 15,
                        height: 1.5,

                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _showVerseQuickActions({
    required int surahNumber,
    required int verseNumber,
    required String arabicText,
  }) async {
    final strings = AppStrings.of(context);
    final key = _verseKey(surahNumber, verseNumber);
    final isHighlighted = _highlightedVerses.contains(key);
    audio.syncReciter();
    final canPlay =
        OfflineQuranService.pin(audio.edition, (surahNumber, verseNumber)) !=
        null;
    final isPlaying = _playingVerseKey == key;
    final isContinuousPlaying = isPlaying && _isContinuousPlaybackActive;

    final local = _offlineService
        .offlineAudio(
          reciterKey: _offlineReciterKey,
          surah: surahNumber,
          ayah: verseNumber,
        )
        .then((bytes) => bytes != null);
    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
            child: Wrap(
              alignment: WrapAlignment.spaceEvenly,
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: Text(
                    '$key · ${Quran.getSurahName(surahNumber)}',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),

                SizedBox(
                  width: double.infinity,
                  child: FutureBuilder<bool>(
                    future: local,
                    builder: (_, status) {
                      if (status.hasError) {
                        return Text(
                          words(
                            context,
                            'Could not check saved audio. Try again from Downloads.',
                            'የተቀመጠውን ድምፅ ማረጋገጥ አልተቻለም።',
                          ),
                          textAlign: TextAlign.center,
                        );
                      }
                      if (!canPlay) {
                        return Text(
                          words(
                            context,
                            'This recording is unavailable in this build.',
                            'ይህ ቅጂ በዚህ ስሪት አይገኝም።',
                          ),
                          textAlign: TextAlign.center,
                        );
                      }
                      final saved = status.data == true;
                      return Text(
                        saved
                            ? words(
                                context,
                                interfaceText(
                                  context,
                                  "{v0} · Available offline",
                                  [audio.label(audio.edition)],
                                ),
                                '${audio.label(audio.edition)} · ያለ በይነመረብ ይገኛል',
                              )
                            : status.hasData
                            ? words(
                                context,
                                interfaceText(
                                  context,
                                  "{v0} · Saves as you listen",
                                  [audio.label(audio.edition)],
                                ),
                                '${audio.label(audio.edition)} · ሲያዳምጡ ይቀመጣል',
                              )
                            : audio.label(audio.edition),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      );
                    },
                  ),
                ),
                _buildQuickAction(
                  icon: isPlaying
                      ? Icons.stop_circle_outlined
                      : Icons.play_circle_fill,
                  label: isPlaying ? strings.stopAudio() : strings.playAudio(),
                  onTap: () => Navigator.pop(context, 'audio'),
                ),
                _buildQuickAction(
                  icon: isContinuousPlaying
                      ? Icons.repeat_one_on
                      : Icons.playlist_play,
                  label: isContinuousPlaying
                      ? strings.stopContinuousShort()
                      : words(context, 'Continue audio from here', 'ከዚህ ቀጥል'),
                  onTap: () => Navigator.pop(context, 'continuous'),
                ),
                _buildQuickAction(
                  icon: Icons.record_voice_over_outlined,
                  label: words(context, 'Reciter', 'ቃሪ'),
                  onTap: () => Navigator.pop(context, 'reciter'),
                ),
                _buildQuickAction(
                  icon: Icons.download_for_offline_outlined,
                  label: words(context, 'Downloads', 'ውርዶች'),
                  onTap: () => Navigator.pop(context, 'audio-downloads'),
                ),
                _buildQuickAction(
                  icon: Icons.headphones,
                  label: words(context, 'Player', 'ማጫወቻ'),
                  onTap: () => Navigator.pop(context, 'listen'),
                ),
                _buildQuickAction(
                  icon: Icons.spellcheck,
                  label: words(context, 'Word by word', 'ቃል በቃል'),
                  onTap: () => Navigator.pop(context, 'wordStudy'),
                ),
                _buildQuickAction(
                  icon: Icons.library_books_outlined,
                  label: words(context, 'Deep Tafsir', 'ዝርዝር ተፍሲር'),
                  onTap: () => Navigator.pop(context, 'tafsir'),
                ),
                _buildQuickAction(
                  icon: Icons.translate,
                  label: strings.translationShort(),
                  onTap: () => Navigator.pop(context, 'translation'),
                ),
                _buildQuickAction(
                  icon: isHighlighted ? Icons.highlight_off : Icons.highlight,
                  label: isHighlighted
                      ? strings.unhighlightShort()
                      : strings.highlightShort(),
                  onTap: () => Navigator.pop(context, 'highlight'),
                ),
                _buildQuickAction(
                  icon: Icons.bookmark_added_outlined,
                  label: words(context, 'Resume at this Ayah', 'ከዚህ አንቀጽ ቀጥል'),
                  onTap: () => Navigator.pop(context, 'resume_ayah'),
                ),
                _buildQuickAction(
                  icon: Icons.auto_stories_outlined,
                  label: words(
                    context,
                    'Reflect on this Ayah',
                    'በዚህ አንቀጽ ላይ አስተንትን',
                  ),
                  onTap: () => Navigator.pop(context, 'reflect'),
                ),
                _buildQuickAction(
                  icon: Icons.edit_note,
                  label: words(context, 'Notes & practice', 'ማስታወሻና ልምምድ'),
                  onTap: () => Navigator.pop(context, 'study'),
                ),
                _buildQuickAction(
                  icon: Icons.bookmark_outline,
                  label:
                      (_prefs.getStringList('study.saved') ?? []).contains(key)
                      ? words(context, 'Remove saved verse', 'ከተቀመጡ አስወግድ')
                      : words(context, 'Save verse', 'አንቀጽ አስቀምጥ'),
                  onTap: () => Navigator.pop(context, 'save'),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (!mounted || selected == null) {
      return;
    }

    if (selected == 'reflect') {
      reflect(context, _store!, DateTime.now(), verse: key);
      return;
    }
    if (selected == 'resume_ayah') {
      final page = Quran.getPageNumber(
        surahNumber: surahNumber,
        verseNumber: verseNumber,
      );
      final id = _plan.idFor(page);
      if (page == _currentPage) setState(() => _suppressed = id);
      final saved = await _store!.progressAt(id, key);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              saved
                  ? interfaceText(context, "Resume at {v0} · page {v1}", [
                      key,
                      page,
                    ])
                  : interfaceText(
                      context,
                      "This page is complete or outside your plan.",
                    ),
            ),
          ),
        );
      }
      return;
    }
    if (selected == 'study') {
      final page = await Navigator.push<int>(
        context,
        MaterialPageRoute(
          builder: (_) => StudyScreen(
            initialReference: key,
            listen: _listenFromStudy,
            citation: widget.citation != null,
          ),
        ),
      );
      if (mounted && page != null) {
        _jumpToPage(page, captureReadingPage: true);
      }
      return;
    }
    if (selected == 'save') {
      final saved = (_prefs.getStringList('study.saved') ?? []).toSet();
      if (!saved.add(key)) {
        saved.remove(key);
      }
      await _prefs.setStringList('study.saved', saved.toList());
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              saved.contains(key)
                  ? words(context, 'Verse saved', 'አንቀጽ ተቀምጧል')
                  : words(context, 'Removed from saved', 'ከተቀመጡ ተወግዷል'),
            ),
          ),
        );
      }
      return;
    }
    if (selected == 'reciter') {
      final chosen = await showModalBottomSheet<String>(
        context: context,
        useSafeArea: true,
        showDragHandle: true,
        builder: (sheet) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(
                title: Text(
                  words(context, 'Reciter', 'ቃሪ'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              for (final r in OfflineQuranService.reciterOptions)
                if (r.key != englishRecording)
                  ListTile(
                    title: Text(r.label),
                    selected: audio.edition == r.key,
                    enabled:
                        !audio.busy &&
                        OfflineQuranService.pin(r.key, (
                              surahNumber,
                              verseNumber,
                            )) !=
                            null,
                    trailing: audio.edition == r.key
                        ? const Icon(Icons.check)
                        : null,
                    onTap: () => Navigator.pop(sheet, r.key),
                  ),
            ],
          ),
        ),
      );
      if (mounted && chosen != null && chosen != audio.edition) {
        await audio.chooseReciter(chosen);
      }
      return;
    }
    if (selected == 'audio-downloads') {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => RecitationDownloadsScreen(
            edition: audio.edition,
            page: _currentPage,
          ),
        ),
      );
      if (mounted) audio.syncReciter();
      return;
    }
    if (selected == 'listen') {
      await _listen((surahNumber, verseNumber));
      return;
    }
    if (selected == 'wordStudy') {
      await audio.stop();
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => WordStudy(reference: '$surahNumber:$verseNumber'),
        ),
      );
      return;
    }
    if (selected == 'tafsir' ||
        selected == 'translation' && !_useDownloadedTranslations) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PassageScreen(
            surah: surahNumber,
            ayah: verseNumber,
            prefs: _prefs,
            language: _selectedTranslationLanguage == QuranLanguage.amharic
                ? QuranLanguage.amharic
                : QuranLanguage.english,
            tafsir: selected == 'tafsir',
          ),
        ),
      );
      return;
    }

    if (selected == 'highlight') {
      await _toggleVerseHighlight(
        surahNumber: surahNumber,
        verseNumber: verseNumber,
      );
      return;
    }

    if (selected == 'audio') {
      await _toggleVerseAudio(
        surahNumber: surahNumber,
        verseNumber: verseNumber,
      );
      return;
    }

    if (selected == 'continuous') {
      if (isContinuousPlaying) {
        await _stopContinuousPlayback();
      } else {
        await _startContinuousPlayback(
          surahNumber: surahNumber,
          verseNumber: verseNumber,
        );
      }
      return;
    }

    if (selected == 'translation') {
      await _showVerseTranslation(
        surahNumber: surahNumber,
        verseNumber: verseNumber,
        arabicText: arabicText,
      );
    }
  }

  Widget _buildQuickAction({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final featured = icon == Icons.library_books_outlined;
    return SizedBox(
      width: (MediaQuery.sizeOf(context).width.clamp(220, 640) - 40) / 2,
      child: Material(
        color: featured
            ? theme.colorScheme.primaryContainer
            : theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
            child: Row(
              children: [
                Icon(icon, size: 21, color: theme.colorScheme.primary),
                const SizedBox(width: 10),
                Expanded(child: Text(label, style: theme.textTheme.labelLarge)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _toggleBookmark() async {
    final page = _currentPage;
    final remove = _bookmarkedPage == page;
    try {
      final saved = remove
          ? await _prefs.remove('quran_bookmark')
          : await _prefs.setInt('quran_bookmark', page);
      if (!saved) throw const SaveFailure();
      if (mounted) setState(() => _bookmarkedPage = remove ? -1 : page);
    } catch (_) {
      if (mounted) showProblem(context, AppProblem.storage);
    }
  }

  void _jumpToBookmark() {
    if (_bookmarkedPage <= 0) {
      if (mounted) {
        final strings = AppStrings.of(context);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(strings.noBookmarkSaved())));
      }
      return;
    }

    _jumpToPage(_bookmarkedPage, captureReadingPage: true);
  }

  int _currentVisiblePage() {
    if (!_pageController.hasClients) {
      return _currentPage;
    }
    final index =
        _pageController.page?.round() ?? _pageIndexForNumber(_currentPage);
    return _pageNumberForIndex(index);
  }

  void _jumpToPage(int pageNum, {bool captureReadingPage = false}) {
    if (!_pageController.hasClients) {
      return;
    }

    if (_session?.current != null) audio.browsing = true;
    final targetPage = pageNum.clamp(1, 604);
    final previousPage = _currentVisiblePage();
    if (captureReadingPage && previousPage != targetPage) {
      _returnReadingPage ??= _readingPage;
    }
    final targetIndex = _pageIndexForNumber(targetPage);
    final currentIndex = _pageController.page?.round() ?? targetIndex;
    final distance = (currentIndex - targetIndex).abs();
    final durationMs = (200 + (distance * 10)).clamp(200, 1200);
    _programmaticTargetPage = targetPage;

    if (distance == 0) {
      _programmaticTargetPage = null;
    } else if (distance > 2 || MediaQuery.disableAnimationsOf(context)) {
      _pageController.jumpToPage(targetIndex);
    } else {
      _pageController.animateToPage(
        targetIndex,
        duration: Duration(milliseconds: durationMs),
        curve: Curves.easeOutCubic,
      );
    }

    _readerScaffold.currentState?.closeDrawer();
  }

  void _jumpToReadingPage() {
    final page = _returnReadingPage;
    if (page == null || page == _currentPage) {
      return;
    }
    _jumpToPage(page, captureReadingPage: false);
    if (mounted) {
      setState(() {
        _returnReadingPage = null;
        _lookupVerse = null;
      });
    } else {
      _returnReadingPage = null;
      _lookupVerse = null;
    }
  }

  int _pageIndexForNumber(int pageNum) {
    final clamped = pageNum.clamp(1, 604);
    return clamped - 1;
  }

  int _pageNumberForIndex(int index) {
    final clamped = index.clamp(0, 603);
    return clamped + 1;
  }

  Future<void> _showPageSearchDialog() async {
    final target = await Navigator.push<VerseTarget>(
      context,
      MaterialPageRoute(
        builder: (_) => VerseNavigation(current: _currentPage, prefs: _prefs),
      ),
    );
    if (!mounted || target == null) return;
    setState(() {
      _lookupVerse = target.reference;
      _intentional = false;
    });
    _jumpToPage(target.page, captureReadingPage: true);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final paper = Paper.automatic(context);
    if (_isLoading) {
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: paper.system,
        child: Scaffold(
          backgroundColor: paper.background,
          body: loadFailure ?? const Center(child: CircularProgressIndicator()),
        ),
      );
    }

    final first = Quran.getSurahVersesInPageAsList(_currentPage).first;
    final juz = Quran.getJuzNumber(
      surahNumber: first.surahNumber,
      verseNumber: first.verses.keys.first,
    );
    return Scaffold(
      key: _readerScaffold,
      onDrawerChanged: (open) => setState(() => _drawerOpen = open),
      drawer: _buildIndexDrawer(),
      backgroundColor: paper.background,
      body: ReaderOverlay(
        active: widget.active,
        paper: paper,
        actions: _openVerseActions,
        top: SizedBox(
          height: kToolbarHeight,
          child: AppBar(
            primary: false,
            backgroundColor: paper.background,
            systemOverlayStyle: paper.system,
            leadingWidth: 44,
            actionsPadding: EdgeInsets.zero,
            titleSpacing: 0,
            title: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.manage_search),
                  tooltip: strings.goToPage(),
                  onPressed: _showPageSearchDialog,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${surahTitle(context, Quran.getSurah(first.surahNumber))}\n'
                      '${strings.t("juz_label", vars: {"juz": "$juz"})} · ${strings.pageLabel(_currentPage)}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                onPressed: _zoomPage,
                tooltip: words(context, 'Zoom page', 'ገጽ አጉላ'),
                icon: const Icon(Icons.zoom_in),
              ),
              IconButton(
                icon: const Icon(Icons.school_outlined),
                tooltip: words(context, 'Search and study', 'ፍለጋ እና ጥናት'),
                onPressed: _openStudy,
              ),
              IconButton(
                icon: Icon(
                  _bookmarkedPage == _currentPage
                      ? Icons.bookmark
                      : Icons.bookmark_border,
                  color: _bookmarkedPage == _currentPage
                      ? Theme.of(context).colorScheme.tertiary
                      : null,
                ),
                tooltip: _bookmarkedPage == _currentPage
                    ? strings.removeBookmark()
                    : strings.saveBookmark(),
                onPressed: _toggleBookmark,
              ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert),
                onSelected: (value) async {
                  switch (value) {
                    case 'listen':
                      await _openPlayer();
                      break;
                    case 'resume_listening':
                      audio.syncReciter();
                      if (audio.last != null) {
                        await audio.begin(audio.last!, resume: true);
                      }
                      break;
                    case 'reading_mode':
                      _startReading();
                      break;
                    case 'text_reader':
                      await _readerOptions();
                      break;
                    case 'page_map':
                      await _openMap();
                      break;
                    case 'mark_read':
                    case 'unmark':
                    case 'through':
                      await _manual(value);
                      break;
                    case 'go_page':
                      await _showPageSearchDialog();
                      break;
                    case 'downloads':
                      final result = await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const DownloadsScreen(),
                        ),
                      );
                      if (result == true) {
                        await _reloadDownloadPrefs();
                      }
                      break;
                    case 'bookmark_jump':
                      _jumpToBookmark();
                      break;
                    case 'progress':
                      await showModalBottomSheet<void>(
                        context: context,
                        builder: (_) => SafeArea(
                          child: SingleChildScrollView(
                            child: _buildStatusBar(),
                          ),
                        ),
                      );
                      break;
                    case 'return':
                      _jumpToReadingPage();
                      break;
                    case 'language_picker':
                      await _showTranslationLanguagePicker();
                      break;
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'listen',
                    child: Text(words(context, 'Audio player', 'ማጫወቻ')),
                  ),
                  if (_prefs.getString('reader.listened') case final ref?)
                    PopupMenuItem(
                      value: 'resume_listening',
                      child: Text(
                        words(
                          context,
                          interfaceText(context, "Resume listening · {v0}", [
                            ref,
                          ]),
                          'ድምፅ ይቀጥሉ · $ref',
                        ),
                      ),
                    ),
                  PopupMenuItem(
                    value: 'text_reader',
                    child: Text(interfaceText(context, "Mushaf & text")),
                  ),
                  if (_browsing || _suppressed == _visitId)
                    PopupMenuItem(
                      value: 'reading_mode',
                      child: Text(
                        interfaceText(context, "Start reading this page"),
                      ),
                    ),
                  if (!_store!.paused && _visitId >= _plan.first) ...[
                    if (_plan.pages.containsKey(_visitId))
                      PopupMenuItem(
                        value: 'unmark',
                        child: Text(
                          words(context, 'Unmark page', 'የገጹን ምልክት አንሳ'),
                        ),
                      )
                    else
                      PopupMenuItem(
                        value: 'mark_read',
                        child: Text(
                          words(context, 'Mark page as read', 'ገጹን አንብቤያለሁ'),
                        ),
                      ),
                    if (_plan.next != null && _plan.next! <= _visitId)
                      PopupMenuItem(
                        value: 'through',
                        child: Text(
                          words(
                            context,
                            'Mark up to this page as read',
                            'እስከዚህ ገጽ ተነቧል',
                          ),
                        ),
                      ),
                  ],
                  PopupMenuItem(
                    value: 'page_map',
                    child: Text(words(context, 'Reading map', 'የንባብ ካርታ')),
                  ),
                  PopupMenuItem(
                    value: 'go_page',
                    child: Text(strings.goToPage()),
                  ),
                  PopupMenuItem(
                    value: 'downloads',
                    child: Text(strings.offlineDownloads()),
                  ),
                  PopupMenuItem(
                    value: 'bookmark_jump',
                    child: Text(strings.goToBookmark()),
                  ),
                  PopupMenuItem(
                    value: 'progress',
                    child: Text(words(context, 'Reading progress', 'የንባብ ሂደት')),
                  ),
                  if (_returnReadingPage != null &&
                      _returnReadingPage != _currentPage)
                    PopupMenuItem(
                      value: 'return',
                      child: Text(strings.goToReading()),
                    ),
                  PopupMenuItem(
                    value: 'language_picker',
                    child: Text(strings.translationLanguage()),
                  ),
                ],
              ),
            ],
          ),
        ),
        bottom: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!_audioActive && (_browsing || _suppressed == _visitId))
              TextButton.icon(
                icon: const Icon(Icons.timer_outlined),
                label: Text(interfaceText(context, "Start reading this page")),
                onPressed: _startReading,
              )
            else if (_plan.partial[_visitId] case final resume?)
              Text(
                interfaceText(context, "Resume · Ayah {v0}", [resume]),
                semanticsLabel: interfaceText(context, 'Resume at Ayah {v0}', [
                  resume,
                ]),
              ),
            if (_playingVerseKey case final key?) ...[
              if (!audio.busy && audio.timed && audio.words)
                WordFollower(
                  key: ValueKey(key),
                  player: _audioPlayer,
                  verse: key,
                ),
              MiniListening(audio, () {
                final verse = audio.current;
                if (verse != null) _listen(verse);
              }),
            ],
            if (widget.citation != null)
              TextButton.icon(
                key: const ValueKey('return-to-book'),
                icon: const Icon(Icons.arrow_back),
                label: Text(
                  widget.fromBook
                      ? interfaceText(context, 'Return to the book')
                      : MaterialLocalizations.of(context).backButtonTooltip,
                ),
                onPressed: () => Navigator.maybePop(context),
              )
            else if (_returnReadingPage != null &&
                _returnReadingPage != _currentPage)
              TextButton.icon(
                icon: const Icon(Icons.undo),
                label: Text(
                  words(
                    context,
                    interfaceText(context, "Return to page {v0}", [
                      _returnReadingPage,
                    ]),
                    'ወደ ገጽ $_returnReadingPage ተመለስ',
                  ),
                ),
                onPressed: _jumpToReadingPage,
              ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Flexible(
                  child: TextButton.icon(
                    icon: const Icon(Icons.format_list_numbered_rounded),
                    label: Text(words(context, 'Ayah actions', 'የአንቀጽ አማራጮች')),
                    onPressed: _pickAyah,
                  ),
                ),
                Flexible(
                  child: TextButton.icon(
                    icon: const Icon(Icons.grid_view_rounded),
                    label: Text(words(context, 'Reading map', 'የንባብ ካርታ')),
                    onPressed: _openMap,
                  ),
                ),
              ],
            ),
            if (widget.navigation != null)
              NavigationBarTheme(
                data: NavigationBarTheme.of(
                  context,
                ).copyWith(backgroundColor: paper.background, height: 62),
                child: widget.navigation!,
              ),
          ],
        ),
        canvas: (selected, hold) => PageView.builder(
          controller: _pageController,
          onPageChanged: _onPageChanged,
          itemCount: 604,
          reverse: Directionality.of(context) == TextDirection.ltr,
          // Keep an adjacent page laid out on either side. Never swap the
          // page's parent during a drag: that discards its decoded image.
          allowImplicitScrolling: true,
          itemBuilder: (context, index) => paper.tint(
            MadaniPage(
              onDecoded: (image) {
                final n = index + 1;
                final id = n == _currentPage ? _visitId : _plan.idFor(n);
                return ReadingDwell(
                  store: _store!,
                  id: id,
                  controller: _pageController,
                  active:
                      widget.active &&
                      !_drawerOpen &&
                      !_audioActive &&
                      !_browsing &&
                      n == _currentPage &&
                      _suppressed != id &&
                      selected == null,
                  child: image,
                );
              },
              key: ValueKey(index + 1),
              number: index + 1,
              playing:
                  selected ??
                  _playingVerseKey ??
                  _lookupVerse ??
                  _plan.partial[_plan.idFor(index + 1)],
              highlights: _visiting
                  ? {..._highlightedVerses, ..._cited}
                  : _highlightedVerses,
              options: hold,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openMap() async {
    final active = _plan;
    final target = await Navigator.push<int>(
      context,
      MaterialPageRoute(
        builder: (_) => PageMap(
          plan: active,
          read: {
            for (final id in active.pages.keys)
              if (id > active.offset && id <= active.offset + 604)
                id - active.offset,
          },
          current: _currentPage,
          round: active.round,
          rounds: active.rounds,
        ),
      ),
    );
    if (mounted && target != null) {
      _jumpToPage(target, captureReadingPage: true);
    }
  }

  Future<void> _pickAyah() async {
    final page = _currentPage;
    final dynamic groups = Quran.getSurahVersesInPageAsList(page);
    if (groups == null) return;
    final verses = <(int, int, String)>[
      for (final group in groups)
        for (final verse in group.verses.values)
          (
            group.surahNumber as int,
            verse.verseNumber as int,
            verse.text as String,
          ),
    ];
    final selected = await showModalBottomSheet<int>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: FractionallySizedBox(
          heightFactor: .78,
          child: Column(
            children: [
              Text(
                AppStrings.of(ctx).pageLabel(page),
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              Text(
                words(
                  ctx,
                  'Choose a verse for audio or meaning',
                  'ለድምፅ ወይም ለትርጉም አንቀጽ ይምረጡ',
                ),
              ),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: verses.length,
                  separatorBuilder: (_, _) => const Divider(),
                  itemBuilder: (_, i) {
                    final (surah, verse, text) = verses[i];
                    return ListTile(
                      key: ValueKey('verse-$surah-$verse'),
                      onTap: () => Navigator.pop(ctx, i),
                      title: Text('$surah:$verse'),
                      subtitle: Text(
                        text,
                        textDirection: TextDirection.rtl,
                        style: TextStyle(
                          fontFamily: 'Uthmanic',
                          fontSize: 24,
                          height: 1.8,
                          color: Theme.of(ctx).colorScheme.onSurface,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || selected == null) return;
    final (surah, verse, text) = verses[selected];
    await _showVerseQuickActions(
      surahNumber: surah,
      verseNumber: verse,
      arabicText: text,
    );
  }

  void _zoomPage() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FocusReader(
          initial: _currentPage,
          initialId: _visitId,
          suppressedId: _browsing || _audioActive ? _visitId : _suppressed,
          credit: !_visiting,
          highlights: _highlightedVerses,
          changed: (page) {
            if (_pageController.hasClients) {
              _pageController.jumpToPage(page - 1);
            }
          },
          select: _openVerseActions,
          preferences: _prefs,
        ),
      ),
    );
  }

  Widget _buildStatusBar() {
    final strings = AppStrings.of(context);
    final seconds = _store!.minimumSeconds;
    final day = _plan.on(DateTime.now());
    final dailyProgress = day.progress;
    final monthlyTarget = _plan.total;
    final monthlyProgress = _plan.pages.length / monthlyTarget;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 25),
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_showAudioHint) ...[
            Text(
              words(
                context,
                'Tap to show or hide controls. Hold a verse for actions.',
                'መቆጣጠሪያዎችን ለማሳየት ይንኩ። ለአማራጮች አንቀጹን ተጭነው ይያዙ።',
              ),
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
          ],
          _buildProgressRow(
            'DAILY',
            dailyProgress,
            '${day.done} / ${day.target}',
            action:
                (_returnReadingPage != null &&
                    _returnReadingPage != _currentPage)
                ? TextButton(
                    onPressed: () {
                      Navigator.pop(context);
                      _jumpToReadingPage();
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.primary,
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 28),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(strings.goToReading()),
                  )
                : null,
          ),
          const SizedBox(height: 8),
          _buildProgressRow(
            words(context, 'KHATMAH', 'ኸትማ'),
            monthlyProgress,
            '${_plan.pages.length} / $monthlyTarget',
          ),
          const SizedBox(height: 8),
          Text(
            _plan.pages.containsKey(_visitId)
                ? words(
                    context,
                    interfaceText(context, "Page {v0} · Read", [_currentPage]),
                    'ገጽ $_currentPage · ተነቧል',
                  )
                : _store!.paused ||
                      _visitId < _plan.first ||
                      _suppressed == _visitId
                ? strings.pageLabel(_currentPage)
                : words(
                    context,
                    interfaceText(
                      context,
                      "Page {v0} · {v1} seconds to count as read",
                      [_currentPage, seconds],
                    ),
                    'ገጽ $_currentPage · ለመመዝገብ $seconds ሰከንድ',
                  ),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _buildProgressRow(
    String label,
    double value,
    String trailing, {
    Widget? action,
  }) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(trailing, style: const TextStyle(fontSize: 13)),
                if (action != null) ...[const SizedBox(width: 6), action],
              ],
            ),
          ],
        ),
        const SizedBox(height: 4),
        LinearProgressIndicator(
          value: value,
          minHeight: 4,
          borderRadius: BorderRadius.circular(10),
          backgroundColor: Theme.of(context).colorScheme.outlineVariant,
        ),
      ],
    );
  }

  Widget _buildIndexDrawer() {
    final strings = AppStrings.of(context);
    return Drawer(
      child: Column(
        children: [
          DrawerHeader(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
            ),
            child: Center(
              child: Text(
                strings.surahIndex(),
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onPrimaryContainer,
                  fontSize: 24,
                ),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.bookmark),
            title: Text(strings.goToBookmark()),
            subtitle: Text(
              _bookmarkedPage > 0
                  ? strings.pageLabel(_bookmarkedPage)
                  : strings.noBookmarkSaved(),
            ),
            onTap: _jumpToBookmark,
          ),
          ListTile(
            leading: const Icon(Icons.manage_search),
            title: Text(strings.goToPage()),
            subtitle: Text(strings.jumpToAnyPage()),
            onTap: _showPageSearchDialog,
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView.builder(
              padding: EdgeInsets.zero,
              itemCount: _surahList.length,
              itemBuilder: (context, index) {
                final surah = _surahList[index];
                return ListTile(
                  leading: CircleAvatar(
                    child: Text(
                      '${index + 1}',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  title: Text(surah.name),
                  subtitle: Directionality.of(context) == TextDirection.rtl
                      ? null
                      : Text(surah.nameEnglish),
                  onTap: () {
                    int startPage = Quran.getPageNumber(
                      surahNumber: index + 1,
                      verseNumber: 1,
                    );
                    _jumpToPage(startPage, captureReadingPage: true);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
