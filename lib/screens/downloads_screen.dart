import 'package:baraka30/services/interface_text.dart';
import '../widgets/recovery.dart';
import '../services/app_errors.dart';
import 'study_downloads.dart';
import 'offline_books_panel.dart';
import 'hadith_library.dart';
import 'seerah.dart';
import 'recitation_downloads_screen.dart';
import '../services/resource_manifest.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart';
import 'package:quran_flutter/quran_flutter.dart';

import '../services/offline_quran_service.dart';
import '../services/app_language.dart';

enum DownloadScope { surah, juz, all }

class DownloadsScreen extends StatefulWidget {
  const DownloadsScreen({super.key});

  static const String translationKeyPref = 'offline_translation_key';
  static const String reciterKeyPref = 'offline_reciter_key';
  static const String useDownloadedTranslationPref =
      'use_downloaded_translation';

  @override
  State<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends State<DownloadsScreen>
    with RecoverableLoad {
  final OfflineQuranService _service = OfflineQuranService();
  late final List<Surah> _surahList;
  final bool _isWeb = kIsWeb;

  final Set<int> _selectedSurahs = <int>{};
  final Set<int> _selectedJuz = <int>{};
  final Set<String> _selectedTranslations = <String>{};

  bool get _hasTranslations => approvedDigests.keys.any(
    (id) => id.startsWith('translation/') && resourceAvailable(id),
  );
  bool _useDownloadedTranslations = false;
  bool _isBusy = false;

  String _activeTranslationKey = OfflineQuranService.defaultTranslationKey;
  DownloadScope _scope = DownloadScope.surah;

  String _status = '';
  double _progress = 0;

  @override
  void initState() {
    super.initState();
    _surahList = Quran.getSurahAsList();
    if (!_isWeb && _hasTranslations) loadSafely(_loadPrefs);
  }

  @override
  void dispose() {
    _service.close();
    super.dispose();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      final selected = prefs.getString(DownloadsScreen.translationKeyPref);
      _activeTranslationKey =
          OfflineQuranService.translationOptions
              .where((option) => option.key == selected)
              .firstOrNull
              ?.key ??
          OfflineQuranService.defaultTranslationKey;
      _useDownloadedTranslations =
          prefs.getBool(DownloadsScreen.useDownloadedTranslationPref) ?? false;
    });
  }

  Future<void> _savePrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      DownloadsScreen.translationKeyPref,
      _activeTranslationKey,
    );
    await prefs.setBool(
      DownloadsScreen.useDownloadedTranslationPref,
      _useDownloadedTranslations,
    );
  }

  List<int> _getSelectedSurahs() {
    if (_scope == DownloadScope.all) {
      return _surahList.map((s) => s.number).toList();
    }
    if (_scope == DownloadScope.juz) {
      final Set<int> surahs = <int>{};
      for (final juz in _selectedJuz) {
        final juzSurahs = Quran.getSurahVersesInJuzAsList(juz);
        for (final entry in juzSurahs) {
          surahs.add(entry.surahNumber);
        }
      }
      return surahs.toList()..sort();
    }
    return _selectedSurahs.toList()..sort();
  }

  bool get _selectionAvailable {
    final chapters = _getSelectedSurahs();
    final translations = _selectedTranslations.isEmpty
        ? {_activeTranslationKey}
        : _selectedTranslations;
    return chapters.every(
      (chapter) => translations.every(
        (key) => resourceAvailable('translation/$key/$chapter'),
      ),
    );
  }

  Future<void> _startDownload() async {
    if (_isBusy || !_selectionAvailable) {
      return;
    }

    final strings = AppStrings.of(context);

    if (_isWeb) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(strings.offlineNotSupportedWeb())));
      return;
    }

    final surahs = _getSelectedSurahs();
    if (surahs.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(strings.selectAtLeastOne())));
      return;
    }

    final translations = _selectedTranslations.isEmpty
        ? <String>[_activeTranslationKey]
        : _selectedTranslations.toList();

    setState(() {
      _isBusy = true;
      _status = strings.startingDownloads();
      _progress = 0;
    });

    try {
      final totalSteps = translations.length * surahs.length;
      var completedSteps = 0;
      for (final key in translations) {
        for (final surah in surahs) {
          setState(() => _status = strings.downloadingTranslation(key, surah));
          await _service.downloadTranslationSurah(key: key, surah: surah);
          if (!mounted) return;
          completedSteps++;
          setState(() => _progress = completedSteps / totalSteps);
        }
      }

      await _savePrefs();
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(strings.downloadsComplete())));
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppProblem.from(
              error,
              fallback: AppProblem.download,
            ).message(strings.language),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isBusy = false;
          _status = '';
        });
      }
    }
  }

  Widget _buildScopeSelector() {
    final strings = AppStrings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          strings.downloadScope(),
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        SegmentedButton<DownloadScope>(
          segments: [
            ButtonSegment(
              value: DownloadScope.surah,
              label: Text(strings.scopeSurah()),
            ),
            ButtonSegment(
              value: DownloadScope.juz,
              label: Text(strings.scopeJuz()),
            ),
            ButtonSegment(
              value: DownloadScope.all,
              label: Text(strings.scopeAll()),
            ),
          ],
          selected: {_scope},
          onSelectionChanged: (value) {
            setState(() {
              _scope = value.first;
            });
          },
        ),
      ],
    );
  }

  Widget _buildSurahList() {
    final strings = AppStrings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          strings.selectSurahs(),
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 220,
          child: ListView.builder(
            itemCount: _surahList.length,
            itemBuilder: (context, index) {
              final surah = _surahList[index];
              final selected = _selectedSurahs.contains(surah.number);
              return CheckboxListTile(
                value: selected,
                title: Text('${surah.number}. ${surahTitle(context, surah)}'),
                subtitle: Text(surah.name),
                dense: true,
                onChanged: (value) {
                  setState(() {
                    if (value == true) {
                      _selectedSurahs.add(surah.number);
                    } else {
                      _selectedSurahs.remove(surah.number);
                    }
                  });
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildJuzList() {
    final strings = AppStrings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          strings.selectJuz(),
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 200,
          child: ListView.builder(
            itemCount: 30,
            itemBuilder: (context, index) {
              final juz = index + 1;
              final selected = _selectedJuz.contains(juz);
              return CheckboxListTile(
                value: selected,
                title: Text(strings.juzLabel(juz)),
                dense: true,
                onChanged: (value) {
                  setState(() {
                    if (value == true) {
                      _selectedJuz.add(juz);
                    } else {
                      _selectedJuz.remove(juz);
                    }
                  });
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildTranslationSelector() {
    final strings = AppStrings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          strings.translations(),
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: OfflineQuranService.translationOptions.map((option) {
            final selected = _selectedTranslations.contains(option.key);
            return FilterChip(
              label: Text(option.label),
              selected: selected,
              onSelected: (value) {
                setState(() {
                  if (value) {
                    _selectedTranslations.add(option.key);
                  } else {
                    _selectedTranslations.remove(option.key);
                  }
                });
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _activeTranslationKey,
          decoration: InputDecoration(labelText: strings.defaultTranslation()),
          items: OfflineQuranService.translationOptions
              .map(
                (option) => DropdownMenuItem(
                  value: option.key,
                  child: Text(option.label),
                ),
              )
              .toList(),
          onChanged: (value) {
            if (value == null) {
              return;
            }
            setState(() => _activeTranslationKey = value);
          },
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(strings.useDownloadedTranslations()),
          value: _useDownloadedTranslations,
          onChanged: (value) =>
              setState(() => _useDownloadedTranslations = value),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(strings.offlineDownloads())),
      body:
          loadFailure ??
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (!_isWeb) ...[
                  const OfflineBooksPanel(),
                  for (final (title, caption, icon, screen) in [
                    (
                      'Tafsir',
                      "Ibn Kathir, Al-Tabari, As-Sa'di, Al-Jalalayn and Al-Qurtubi",
                      Icons.collections_bookmark_outlined,
                      const StudyDownloads(),
                    ),
                    (
                      'Hadith',
                      '16,674 records · 24.1 MB bundled',
                      Icons.library_books_outlined,
                      const HadithLibrary(),
                    ),
                    (
                      'Seerah & Islamic history',
                      '36 chapters · 72 studies · Arabic and Amharic summaries',
                      Icons.history_edu,
                      const Seerah(),
                    ),
                  ])
                    Card(
                      child: ListTile(
                        leading: Icon(icon),
                        title: Text(strings.language.localize(title)),
                        subtitle: Text(strings.language.localize(caption)),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => screen),
                        ),
                      ),
                    ),
                ],
                if (_isWeb)
                  Card(
                    color: Theme.of(context).colorScheme.tertiaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(strings.offlineNotAvailableWeb()),
                    ),
                  ),
                if (!_isWeb &&
                    (defaultTargetPlatform == TargetPlatform.android ||
                        kDebugMode ||
                        approvedDigests.keys.any(
                          (id) =>
                              id.startsWith("audio/") && resourceAvailable(id),
                        )))
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.headphones_outlined),
                      title: Text(
                        strings.language == AppLanguage.amharic
                            ? 'የቁርአን ንባብ'
                            : interfaceText(context, "Recitation downloads"),
                      ),
                      subtitle: Text(
                        !kDebugMode &&
                                !approvedDigests.keys.any(
                                  (id) =>
                                      id.startsWith('audio/') &&
                                      resourceAvailable(id),
                                )
                            ? (strings.language == AppLanguage.amharic
                                  ? 'የግል ቅጂዎችን በሱራ ያስቀምጡ'
                                  : 'Save your own recordings by surah')
                            : strings.language == AppLanguage.amharic
                            ? 'ሱራ ወይም ጁዝ ያውርዱ'
                            : interfaceText(
                                context,
                                'Save a Surah or Juz for offline listening',
                              ),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const RecitationDownloadsScreen(),
                        ),
                      ),
                    ),
                  ),
                if (!_isWeb && !_hasTranslations) ...[
                  Card(
                    child: ListTile(
                      onTap: () => Navigator.pushNamed(context, '/quran'),
                      leading: const Icon(Icons.offline_pin_outlined),
                      title: Text(
                        strings.language == AppLanguage.amharic
                            ? 'የቁርአን ገጾች'
                            : interfaceText(context, "Mushaf pages"),
                      ),
                      subtitle: Text(
                        strings.language == AppLanguage.amharic
                            ? '604 ገጾችን ያለ በይነመረብ ማንበብ ይችላሉ።'
                            : interfaceText(
                                context,
                                "604 pages · 71.3 MB bundled. Bundled books update with the app.",
                              ),
                      ),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.hourglass_empty),
                    title: Text(
                      strings.language == AppLanguage.amharic
                          ? 'ትርጉም'
                          : interfaceText(context, "Translations"),
                    ),
                    subtitle: Text(
                      strings.language == AppLanguage.amharic
                          ? 'ማረጋገጫ እስኪያገኙ ድረስ ማውረድ አይቻልም።'
                          : interfaceText(
                              context,
                              "Downloads are waiting for independent review.",
                            ),
                    ),
                  ),
                ] else if (!_isWeb) ...[
                  _buildScopeSelector(),
                  const SizedBox(height: 16),
                  if (_scope == DownloadScope.surah) _buildSurahList(),
                  if (_scope == DownloadScope.juz) _buildJuzList(),
                  if (_scope == DownloadScope.all)
                    Text(
                      strings.allSurahsDownloaded(),
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  const SizedBox(height: 16),
                  _buildTranslationSelector(),
                  const SizedBox(height: 16),
                  if (!_selectionAvailable)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.info_outline),
                      title: Text(
                        strings.language == AppLanguage.amharic
                            ? 'የተመረጡት ፋይሎች ማረጋገጫ እስኪያገኙ ድረስ ማውረድ አይቻልም። የቁርአን ገጾችን ያለ በይነመረብ ማንበብ ይችላሉ።'
                            : interfaceText(
                                context,
                                "These downloads are waiting for review. All 604 Mushaf pages are already available offline.",
                              ),
                      ),
                    ),
                  ElevatedButton.icon(
                    onPressed: _isBusy || !_selectionAvailable
                        ? null
                        : _startDownload,
                    icon: const Icon(Icons.download),
                    label: Text(strings.startDownload()),
                  ),
                  if (_isBusy) ...[
                    const SizedBox(height: 12),
                    LinearProgressIndicator(
                      value: _progress == 0 ? null : _progress,
                    ),
                    const SizedBox(height: 8),
                    Text(_status),
                  ],
                ],
              ],
            ),
          ),
    );
  }
}
