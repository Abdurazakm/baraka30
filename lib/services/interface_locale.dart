import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'language_catalog.dart';

const interfaceDelegates = <LocalizationsDelegate<dynamic>>[
  _RegionalDelegate(),
  _RegionalCupertinoDelegate(),
  _RegionalWidgetsDelegate(),
  ...GlobalMaterialLocalizations.delegates,
];

// Flutter ships Arabic and Amharic but has no Material delegate for these three.
class _RegionalDelegate extends LocalizationsDelegate<MaterialLocalizations> {
  const _RegionalDelegate();

  @override
  bool isSupported(Locale locale) =>
      const {'om', 'ti', 'so'}.contains(locale.languageCode);

  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      SynchronousFuture<MaterialLocalizations>(
        _RegionalMaterial(InterfaceLanguage.fromCode(locale.languageCode)),
      );

  @override
  bool shouldReload(_RegionalDelegate old) => false;
}

class _RegionalMaterial extends DefaultMaterialLocalizations {
  const _RegionalMaterial(this.language);
  final AppLanguage language;
  @override
  String get dateSeparator => language.localize(super.dateSeparator);
  @override
  String get dateHelpText => language.localize(super.dateHelpText);
  @override
  String get selectYearSemanticsLabel =>
      language.localize(super.selectYearSemanticsLabel);
  @override
  String get unspecifiedDate => language.localize(super.unspecifiedDate);
  @override
  String get unspecifiedDateRange =>
      language.localize(super.unspecifiedDateRange);
  @override
  String get dateInputLabel => language.localize(super.dateInputLabel);
  @override
  String get dateRangeStartLabel =>
      language.localize(super.dateRangeStartLabel);
  @override
  String get dateRangeEndLabel => language.localize(super.dateRangeEndLabel);
  @override
  String get invalidDateFormatLabel =>
      language.localize(super.invalidDateFormatLabel);
  @override
  String get invalidDateRangeLabel =>
      language.localize(super.invalidDateRangeLabel);
  @override
  String get dateOutOfRangeLabel =>
      language.localize(super.dateOutOfRangeLabel);
  @override
  String get saveButtonLabel => language.localize(super.saveButtonLabel);
  @override
  String get datePickerHelpText => language.localize(super.datePickerHelpText);
  @override
  String get dateRangePickerHelpText =>
      language.localize(super.dateRangePickerHelpText);
  @override
  String get calendarModeButtonLabel =>
      language.localize(super.calendarModeButtonLabel);
  @override
  String get inputDateModeButtonLabel =>
      language.localize(super.inputDateModeButtonLabel);
  @override
  String get timePickerDialHelpText =>
      language.localize(super.timePickerDialHelpText);
  @override
  String get timePickerInputHelpText =>
      language.localize(super.timePickerInputHelpText);
  @override
  String get timePickerHourLabel =>
      language.localize(super.timePickerHourLabel);
  @override
  String get timePickerMinuteLabel =>
      language.localize(super.timePickerMinuteLabel);
  @override
  String get invalidTimeLabel => language.localize(super.invalidTimeLabel);
  @override
  String get dialModeButtonLabel =>
      language.localize(super.dialModeButtonLabel);
  @override
  String get inputTimeModeButtonLabel =>
      language.localize(super.inputTimeModeButtonLabel);
  @override
  String get openAppDrawerTooltip =>
      language.localize(super.openAppDrawerTooltip);
  @override
  String get backButtonTooltip => language.localize(super.backButtonTooltip);
  @override
  String get clearButtonTooltip => language.localize(super.clearButtonTooltip);
  @override
  String get closeButtonTooltip => language.localize(super.closeButtonTooltip);
  @override
  String get deleteButtonTooltip =>
      language.localize(super.deleteButtonTooltip);
  @override
  String get moreButtonTooltip => language.localize(super.moreButtonTooltip);
  @override
  String get nextMonthTooltip => language.localize(super.nextMonthTooltip);
  @override
  String get previousMonthTooltip =>
      language.localize(super.previousMonthTooltip);
  @override
  String get nextPageTooltip => language.localize(super.nextPageTooltip);
  @override
  String get previousPageTooltip =>
      language.localize(super.previousPageTooltip);
  @override
  String get firstPageTooltip => language.localize(super.firstPageTooltip);
  @override
  String get lastPageTooltip => language.localize(super.lastPageTooltip);
  @override
  String get showMenuTooltip => language.localize(super.showMenuTooltip);
  @override
  String get drawerLabel => language.localize(super.drawerLabel);
  @override
  String get menuBarMenuLabel => language.localize(super.menuBarMenuLabel);
  @override
  String get popupMenuLabel => language.localize(super.popupMenuLabel);
  @override
  String get dialogLabel => language.localize(super.dialogLabel);
  @override
  String get alertDialogLabel => language.localize(super.alertDialogLabel);
  @override
  String get searchFieldLabel => language.localize(super.searchFieldLabel);
  @override
  String get currentDateLabel => language.localize(super.currentDateLabel);
  @override
  String get selectedDateLabel => language.localize(super.selectedDateLabel);
  @override
  String get scrimLabel => language.localize(super.scrimLabel);
  @override
  String get bottomSheetLabel => language.localize(super.bottomSheetLabel);
  @override
  String get licensesPageTitle => language.localize(super.licensesPageTitle);
  @override
  String get rowsPerPageTitle => language.localize(super.rowsPerPageTitle);
  @override
  String get cancelButtonLabel => language.localize(super.cancelButtonLabel);
  @override
  String get closeButtonLabel => language.localize(super.closeButtonLabel);
  @override
  String get continueButtonLabel =>
      language.localize(super.continueButtonLabel);
  @override
  String get copyButtonLabel => language.localize(super.copyButtonLabel);
  @override
  String get cutButtonLabel => language.localize(super.cutButtonLabel);
  @override
  String get scanTextButtonLabel =>
      language.localize(super.scanTextButtonLabel);
  @override
  String get okButtonLabel => language.localize(super.okButtonLabel);
  @override
  String get pasteButtonLabel => language.localize(super.pasteButtonLabel);
  @override
  String get selectAllButtonLabel =>
      language.localize(super.selectAllButtonLabel);
  @override
  String get lookUpButtonLabel => language.localize(super.lookUpButtonLabel);
  @override
  String get searchWebButtonLabel =>
      language.localize(super.searchWebButtonLabel);
  @override
  String get shareButtonLabel => language.localize(super.shareButtonLabel);
  @override
  String get viewLicensesButtonLabel =>
      language.localize(super.viewLicensesButtonLabel);
  @override
  String get anteMeridiemAbbreviation =>
      language.localize(super.anteMeridiemAbbreviation);
  @override
  String get postMeridiemAbbreviation =>
      language.localize(super.postMeridiemAbbreviation);
  @override
  String get timePickerHourModeAnnouncement =>
      language.localize(super.timePickerHourModeAnnouncement);
  @override
  String get timePickerMinuteModeAnnouncement =>
      language.localize(super.timePickerMinuteModeAnnouncement);
  @override
  String get modalBarrierDismissLabel =>
      language.localize(super.modalBarrierDismissLabel);
  @override
  String get menuDismissLabel => language.localize(super.menuDismissLabel);
  @override
  String get reorderItemUp => language.localize(super.reorderItemUp);
  @override
  String get reorderItemDown => language.localize(super.reorderItemDown);
  @override
  String get reorderItemLeft => language.localize(super.reorderItemLeft);
  @override
  String get reorderItemRight => language.localize(super.reorderItemRight);
  @override
  String get reorderItemToEnd => language.localize(super.reorderItemToEnd);
  @override
  String get reorderItemToStart => language.localize(super.reorderItemToStart);
  @override
  String get refreshIndicatorSemanticLabel =>
      language.localize(super.refreshIndicatorSemanticLabel);
}

class _RegionalCupertinoDelegate
    extends LocalizationsDelegate<CupertinoLocalizations> {
  const _RegionalCupertinoDelegate();

  @override
  bool isSupported(Locale locale) =>
      const _RegionalDelegate().isSupported(locale);

  @override
  Future<CupertinoLocalizations> load(Locale locale) =>
      SynchronousFuture<CupertinoLocalizations>(
        _RegionalCupertino(InterfaceLanguage.fromCode(locale.languageCode)),
      );

  @override
  bool shouldReload(_RegionalCupertinoDelegate old) => false;
}

class _RegionalCupertino extends DefaultCupertinoLocalizations {
  const _RegionalCupertino(this.language);
  final AppLanguage language;
  @override
  String get anteMeridiemAbbreviation => language.localize('AM');
  @override
  String get postMeridiemAbbreviation => language.localize('PM');
  @override
  String get todayLabel => language.localize('Today');
  @override
  String get alertDialogLabel => language.localize('Alert');
  @override
  String get cutButtonLabel => language.localize('Cut');
  @override
  String get copyButtonLabel => language.localize('Copy');
  @override
  String get pasteButtonLabel => language.localize('Paste');
  @override
  String get clearButtonLabel => language.localize('Clear');
  @override
  String get noSpellCheckReplacementsLabel => language.localize('No matches');
  @override
  String get selectAllButtonLabel => language.localize('Select all');
  @override
  String get lookUpButtonLabel => language.localize('Look Up');
  @override
  String get searchWebButtonLabel => language.localize('Search Web');
  @override
  String get shareButtonLabel => language.localize('Share');
  @override
  String get searchTextFieldPlaceholderLabel => language.localize('Search');
  @override
  String get modalBarrierDismissLabel => language.localize('Dismiss');
  @override
  String get menuDismissLabel => language.localize('Dismiss menu');
  @override
  String get cancelButtonLabel => language.localize('Cancel');
  @override
  String get backButtonLabel => language.localize('Back');
  @override
  String get expansionTileExpandedHint =>
      language.localize('double tap to collapse');
  @override
  String get expansionTileCollapsedHint =>
      language.localize('double tap to expand');
  @override
  String get expansionTileExpandedTapHint => language.localize('Collapse');
  @override
  String get expansionTileCollapsedTapHint =>
      language.localize('Expand for more details');
  @override
  String get expandedHint => language.localize('Collapsed');
  @override
  String get collapsedHint => language.localize('Expanded');
}

class _RegionalWidgetsDelegate
    extends LocalizationsDelegate<WidgetsLocalizations> {
  const _RegionalWidgetsDelegate();

  @override
  bool isSupported(Locale locale) =>
      const _RegionalDelegate().isSupported(locale);

  @override
  Future<WidgetsLocalizations> load(Locale locale) =>
      SynchronousFuture<WidgetsLocalizations>(
        _RegionalWidgets(InterfaceLanguage.fromCode(locale.languageCode)),
      );

  @override
  bool shouldReload(_RegionalWidgetsDelegate old) => false;
}

class _RegionalWidgets extends DefaultWidgetsLocalizations {
  const _RegionalWidgets(this.language);
  final AppLanguage language;
  @override
  String get reorderItemUp => language.localize('Move up');
  @override
  String get reorderItemDown => language.localize('Move down');
  @override
  String get reorderItemLeft => language.localize('Move left');
  @override
  String get reorderItemRight => language.localize('Move right');
  @override
  String get reorderItemToEnd => language.localize('Move to the end');
  @override
  String get reorderItemToStart => language.localize('Move to the start');
  @override
  String get searchResultsFound => language.localize('Search results found');
  @override
  String get noResultsFound => language.localize('No matches');
  @override
  String get copyButtonLabel => language.localize('Copy');
  @override
  String get cutButtonLabel => language.localize('Cut');
  @override
  String get pasteButtonLabel => language.localize('Paste');
  @override
  String get selectAllButtonLabel => language.localize('Select all');
  @override
  String get lookUpButtonLabel => language.localize('Look Up');
  @override
  String get searchWebButtonLabel => language.localize('Search Web');
  @override
  String get shareButtonLabel => language.localize('Share');
}
