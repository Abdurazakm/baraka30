import '../features/khatmah/store.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'language_catalog.dart';
import 'app_errors.dart';
export 'language_catalog.dart' show AppLanguage, InterfaceLanguage;

class AppLanguageController extends ChangeNotifier {
  static const String prefKey = 'app_language_code';

  AppLanguage _language = AppLanguage.english;
  AppLanguage get language => _language;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString(prefKey);
    _language = InterfaceLanguage.fromCode(code);
    notifyListeners();
  }

  Future<void> setLanguage(AppLanguage language) async {
    if (_language == language) {
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    try {
      if (!await prefs.setString(prefKey, _languageCode(language))) {
        throw const SaveFailure();
      }
    } catch (_) {
      await prefs.reload();
      rethrow;
    }
    _language = language;
    notifyListeners();
    if (prefs.containsKey(KhatmahStore.key)) {
      await KhatmahStore(prefs).refresh();
    }
  }

  static String _languageCode(AppLanguage language) => language.code;
}

class AppLanguageScope extends InheritedNotifier<AppLanguageController> {
  const AppLanguageScope({
    super.key,
    required AppLanguageController controller,
    required super.child,
  }) : super(notifier: controller);

  static AppLanguageController of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<AppLanguageScope>();
    if (scope == null || scope.notifier == null) {
      throw StateError('AppLanguageScope is missing from the widget tree.');
    }
    return scope.notifier!;
  }
}

class AppStrings {
  AppStrings(this.language);

  final AppLanguage language;

  static AppStrings of(BuildContext context) {
    final controller = AppLanguageScope.of(context);
    return AppStrings(controller.language);
  }

  static AppStrings forLanguage(AppLanguage language) {
    return AppStrings(language);
  }

  String t(String key, {Map<String, String> vars = const {}}) {
    final value =
        languageCatalog[language]?[key] ??
        languageCatalog[AppLanguage.english]?[key] ??
        key;
    var output = value;
    vars.forEach((k, v) {
      output = output.replaceAll('{$k}', v);
    });
    return output;
  }

  String appTitle() => t('app_title');
  String navHome() => t('nav_home');
  String navDhikr() => t('nav_dhikr');
  String navQuran() => t('nav_quran');
  String navPlanner() => t('nav_planner');

  String languageLabel() => t('language');
  String english() => t('english');
  String amharic() => t('amharic');
  String cancel() => t('cancel');
  String ok() => t('ok');
  String yes() => t('yes');
  String no() => t('no');

  String ramadanDay(int day) => t('ramadan_day', vars: {'day': day.toString()});
  String hijriDate(String month, int day, int year) => t(
    'hijri_date',
    vars: {'month': month, 'day': day.toString(), 'year': year.toString()},
  );
  String lastTenNights() => t('last_ten_nights');
  String assalamuAlaikum() => t('assalamu_alaikum');
  String heroRamadanMessage(int day) =>
      t('hero_ramadan_message', vars: {'day': day.toString()});
  String heroMonthMessage(String month) =>
      t('hero_month_message', vars: {'month': month});
  String heroRead() => t('hero_read');
  String heroDhikr() => t('hero_dhikr');
  String heroDua() => t('hero_dua');
  String todaysInspiration() => t('todays_inspiration');
  String dailyChecklist() => t('daily_checklist');
  String dailyNiyyah() => t('daily_niyyah');
  String niyyahText() => t('niyyah_text');
  String fasting() => t('fasting');
  String untilPrayer(String prayer) =>
      t('until_prayer', vars: {'prayer': prayer});
  String localTime() => t('local_time');
  String locationRequiredTitle() => t('location_required_title');
  String locationRequiredMessage() => t('location_required_message');
  String locationServiceOffMessage() => t('location_service_off_message');
  String locationDeniedMessage() => t('location_denied_message');
  String locationDeniedForeverMessage() => t('location_denied_forever_message');
  String locationUnableMessage() => t('location_unable_message');
  String lastLocationUpdated(String value) =>
      t('last_location_updated', vars: {'time': value});
  String retry() => t('retry');
  String locationSettings() => t('location_settings');
  String appSettings() => t('app_settings');
  String sunnahTipMorning() => t('sunnah_tip_morning');
  String sunnahTipEvening() => t('sunnah_tip_evening');

  String checklistFajr(int pages) =>
      t('checklist_fajr', vars: {'pages': pages.toString()});
  String checklistDhuhr(int pages) =>
      t('checklist_dhuhr', vars: {'pages': pages.toString()});
  String checklistAsr(int pages) =>
      t('checklist_asr', vars: {'pages': pages.toString()});
  String checklistMaghrib(int pages) =>
      t('checklist_maghrib', vars: {'pages': pages.toString()});
  String checklistIsha(int pages) =>
      t('checklist_isha', vars: {'pages': pages.toString()});
  String checklistTaraweeh() => t('checklist_taraweeh');
  String checklistDhikr() => t('checklist_dhikr');

  String ramadanPlanner() => t('ramadan_planner');
  String todaysProgress() => t('todays_progress');
  String monthlyProgress() => t('monthly_progress');
  String quranCompletionGoal() => t('quran_completion_goal');
  String dailyReadingSchedule() => t('daily_reading_schedule');
  String dailyQuranTarget() => t('daily_quran_target');
  String monthlyQuranTarget() => t('monthly_quran_target');
  String goalSetMessage(int value) => t(
    'goal_set_message',
    vars: {'value': value.toString(), 'plural': _roundEnding(value)},
  );
  String _roundEnding(int value) =>
      language == AppLanguage.english && value != 1 ? 's' : '';
  String readDailyProgress(int read, String target) => t(
    'read_daily_progress',
    vars: {'read': read.toString(), 'target': target},
  );
  String readMonthlyProgress(int read, String target) => t(
    'read_monthly_progress',
    vars: {'read': read.toString(), 'target': target},
  );
  String roundLabel(int value) => t(
    'round_label',
    vars: {'value': value.toString(), 'plural': _roundEnding(value)},
  );
  String totalPagesLabel() => t('total_pages');
  String dailyGoalLabel() => t('daily_goal');
  String pagesLabel() => t('pages');

  String tasbih() => t('tasbih');
  String resetCounter() => t('reset_counter');
  String tapCircle() => t('tap_circle');
  String setsCompleted(int count) =>
      t('sets_completed', vars: {'count': count.toString()});
  String customDhikr() => t('custom_dhikr');

  String offlineDownloads() => t('offline_downloads');
  String downloadScope() => t('download_scope');
  String scopeSurah() => t('scope_surah');
  String scopeJuz() => t('scope_juz');
  String scopeAll() => t('scope_all');
  String juzLabel(int juz) => t('juz_label', vars: {'juz': juz.toString()});
  String vibrationOn() => t('vibration_on');
  String vibrationOff() => t('vibration_off');
  String selectSurahs() => t('select_surahs');
  String selectJuz() => t('select_juz');
  String translations() => t('translations');
  String defaultTranslation() => t('default_translation');
  String useDownloadedTranslations() => t('use_downloaded_translations');
  String audio() => t('audio');
  String reciter() => t('reciter');
  String useDownloadedAudio() => t('use_downloaded_audio');
  String offlineNotSupportedWeb() => t('offline_not_supported_web');
  String selectAtLeastOne() => t('select_at_least_one');
  String startingDownloads() => t('starting_downloads');
  String downloadingTranslation(String key, int surah) => t(
    'downloading_translation',
    vars: {'key': key, 'surah': surah.toString()},
  );
  String downloadingAudio(int surah) =>
      t('downloading_audio', vars: {'surah': surah.toString()});
  String downloadsComplete() => t('downloads_complete');
  String downloadFailed(String error) =>
      t('download_failed', vars: {'error': error});
  String downloadTranslations() => t('download_translations');
  String downloadAudio() => t('download_audio');
  String startDownload() => t('start_download');
  String allSurahsDownloaded() => t('all_surahs_downloaded');
  String offlineNotAvailableWeb() => t('offline_not_available_web');

  String pageLabel(int page) =>
      t('page_label', vars: {'page': page.toString()});
  String goToPage() => t('go_to_page');
  String goToPageTitle() => t('go_to_page_title');
  String pageNumberLabel() => t('page_number_label');
  String pageNumberHint() => t('page_number_hint');
  String enterPageError() => t('enter_page_error');
  String goButton() => t('go_button');
  String pageNotFound() => t('page_not_found');
  String surahIndex() => t('surah_index');
  String goToBookmark() => t('go_to_bookmark');
  String noBookmarkSaved() => t('no_bookmark_saved');
  String toggleTranslation() => t('toggle_translation');
  String translationLanguage() => t('translation_language');
  String playAudio() => t('play_audio');
  String stopAudio() => t('stop_audio');
  String highlightVerse() => t('highlight_verse');
  String removeHighlight() => t('remove_highlight');
  String showTranslation() => t('show_translation');
  String hideTranslation() => t('hide_translation');
  String playContinuously() => t('play_continuously');
  String playContinuouslyShort() => t('play_continuously_short');
  String stopContinuous() => t('stop_continuous');
  String stopContinuousShort() => t('stop_continuous_short');
  String keepPlayingSubtitle() => t('keep_playing_subtitle');
  String continuousTapPlayOn() => t('continuous_tap_play_on');
  String continuousTapPlayOff() => t('continuous_tap_play_off');
  String jumpToAnyPage() => t('jump_to_any_page');
  String accidentalSurahOpenedHint() => t('accidental_surah_opened_hint');
  String returnToPreviousPageAction() => t('return_to_previous_page_action');
  String backToReadingPageLabel(int page) =>
      t('back_to_reading_page_label', vars: {'page': page.toString()});
  String goToReading() => t('go_to_reading');
  String translationShort() => t('translation_short');
  String highlightShort() => t('highlight_short');
  String unhighlightShort() => t('unhighlight_short');
  String saveBookmark() => t('save_bookmark');
  String removeBookmark() => t('remove_bookmark');
  String playingVerse() => t('playing_verse');
  String continuousPlaybackActive() => t('continuous_playback_active');
  String continuousPlaybackFinished() => t('continuous_playback_finished');
  String couldNotPlayVerse() => t('could_not_play_verse');
  String couldNotStartContinuous() => t('could_not_start_continuous');
  String couldNotContinue() => t('could_not_continue');
  String tipTapVerse() => t('tip_tap_verse');
  String prayerFajr() => t('prayer_fajr');
  String prayerDhuhr() => t('prayer_dhuhr');
  String prayerAsr() => t('prayer_asr');
  String prayerMaghrib() => t('prayer_maghrib');
  String prayerIsha() => t('prayer_isha');
  String ayahOfDay() => t('ayah_of_day');
  String ayahLoading() => t('ayah_loading');
  String checking() => t('checking');
}
