import 'package:quran_flutter/quran_flutter.dart' show Surah;
import 'package:flutter/widgets.dart';
import 'app_language.dart';

/// Only localize the message template. Values may include private user text.
String interfaceText(
  BuildContext context,
  String template, [
  List<Object?> values = const [],
]) {
  final language =
      context
          .dependOnInheritedWidgetOfExactType<AppLanguageScope>()
          ?.notifier
          ?.language ??
      AppLanguage.english;
  final localized = language.localize(template);
  if (values.isEmpty) return localized;
  return localized.replaceAllMapped(RegExp(r'\{v(\d+)\}'), (m) {
    final i = int.parse(m[1]!);
    return i < values.length ? values[i].toString() : m[0]!;
  });
}

String interfaceDuration(BuildContext context, int seconds) {
  if (seconds < 60) return interfaceText(context, '{v0}s', [seconds]);
  final minutes = seconds ~/ 60;
  return minutes < 60
      ? interfaceText(context, '{v0} min', [minutes])
      : interfaceText(context, '{v0} h {v1} min', [
          minutes ~/ 60,
          minutes % 60,
        ]);
}

/// The bundled edition contains Arabic names and Latin transliterations.
String surahTitle(BuildContext context, Surah surah) =>
    context
            .dependOnInheritedWidgetOfExactType<AppLanguageScope>()
            ?.notifier
            ?.language ==
        AppLanguage.arabic
    ? surah.name
    : surah.nameEnglish;

/// Preserve the author-provided Arabic and Amharic versions of study controls.
String studyLabel(
  BuildContext context,
  String english,
  String arabic,
  String amharic,
) {
  final language = context
      .dependOnInheritedWidgetOfExactType<AppLanguageScope>()
      ?.notifier
      ?.language;
  return switch (language) {
    AppLanguage.arabic => arabic,
    AppLanguage.amharic => amharic,
    _ => interfaceText(context, english),
  };
}
