import 'dart:convert';
import 'dart:io';

import 'package:baraka30/services/hadith_search.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final report = HadithRecord(0, [
    42,
    3,
    'إِنَّمَا الأَعْمَالُ',
    'Narrated Aisha: Faithful, patient and kind. (2:143-145)',
    'Sahih · collection',
  ], 'Knowledge');

  test(
    'Keyword, phrase and reference searches keep their distinct semantics',
    () {
      for (final s in [
        'kind patient',
        '"patient and kind"',
        '“patient and” kind',
        '"انما الاعمال"',
        '#٤٢',
        '۴۲',
        'Bukhari #42',
        'chapter: 3',
        'chapter knowledge',
        'الباب ٣',
        'hadith 42',
      ]) {
        expect(HadithQuery(s).matches(report), isTrue, reason: s);
      }
      for (final s in [
        '"faith"',
        '"patient kind"',
        'Muslim #42',
        '#4',
        'chapter 42',
        'charity',
        '2:14',
        '3:42',
      ]) {
        expect(HadithQuery(s).matches(report), isFalse, reason: s);
      }
      expect(HadithQuery('faith', phrase: true).matches(report), isFalse);
      expect(
        HadithQuery('patient and kind', phrase: true).matches(report),
        isTrue,
      );
      expect(HadithQuery('Aisha').matches(report, narratorOnly: true), isTrue);
      expect(HadithQuery('kind').matches(report, narratorOnly: true), isFalse);
      expect(hadithExcerpt(report, HadithQuery('الاعمال')).hit, 'الأَعْمَالُ');
      expect(
        hadithExcerpt(report, HadithQuery('"faithful patient"')).hit,
        'Faithful, patient',
      );
      expect(
        hadithExcerpt(report, HadithQuery('"انما الاعمال"')).hit,
        report.ar,
      );
      expect(hadithExcerpt(report, HadithQuery('2:144')).hit, '(2:143-145)');
    },
  );

  test(
    'Citations support both numbering styles and canonical Roman surahs',
    () {
      final citations = hadithCitations(
        '(96.1, 96.2, 96.3) (xlix. 2-5) (٢:١٤٣) (18.54 up to 18.82) (ii 285)',
      );
      expect(citations.map((v) => v.label), [
        '96:1',
        '96:2',
        '96:3',
        '49:2–5',
        '2:143',
        '18:54–82',
        '2:285',
      ]);
      expect(
        hadithCitations('2.5 (115:1) (1:8) (2:0) (Iiii 6) (3:4-2) (2:255-3:6)'),
        isEmpty,
      );
      expect(HadithQuery('٢ : ١٤٤').matches(report), isTrue);
      expect(HadithQuery('Quran 2:145').matches(report), isTrue);
    },
  );

  test(
    'Source scopes exclude introductions, extracted phrases and citations',
    () {
      expect(report.sahihCollection, isTrue);
      for (final (book, chapter, grade) in [
        (1, 0, 'Grade not supplied'),
        (2, 1, 'Sahih · cited source'),
        (3, 0, 'In text · صحيح'),
      ]) {
        final row = HadithRecord(book, [1, chapter, '', '', grade], '');
        expect(row.sahihCollection, isFalse);
        expect(row.grade, isNot(contains('Sahih')));
      }
    },
  );

  test(
    'All bundled collections are searchable by ID and chapter, with real verse links',
    () {
      final scopes = <int>[];
      for (final (i, file) in hadithFiles.indexed) {
        final records = parseHadith(
          i,
          utf8.decode(File('assets/data/$file.json').readAsBytesSync()),
        );
        final ref = HadithQuery('${hadithBooks[i]} #1');
        expect(records.where((h) => ref.matches(h)).single.id, '$i:1');
        expect(
          HadithQuery(
            'chapter ${records.first.chapterId}',
          ).matches(records.first),
          isTrue,
        );
        scopes.add(records.where((h) => h.sahihCollection).length);
        final example = ['96:1', '88:22', '2:255', null][i];
        if (example != null) {
          final query = HadithQuery(example);
          expect(records.any((h) => query.matches(h)), isTrue, reason: file);
        }
      }
      expect(scopes, [7277, 7368, 0, 0]);
    },
  );
}
