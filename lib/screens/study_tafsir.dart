import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/quran_finder.dart';
import '../tafsir/repository.dart';
import 'passage_screen.dart';

class StudyTafsir extends StatelessWidget {
  const StudyTafsir({
    super.key,
    required this.ref,
    required this.text,
    required this.prefs,
    this.repositoryFactory,
  });
  final StudyRef ref;
  final StudyText text;
  final SharedPreferences prefs;
  final TafsirRepository Function()? repositoryFactory;
  @override
  Widget build(BuildContext context) => PassageScreen(
    surah: ref.$1,
    ayah: ref.$2,
    language: text.language,
    studyText: text,
    prefs: prefs,
    tafsir: true,
    repositoryFactory: repositoryFactory,
  );
}
