import 'package:quran_flutter/quran_flutter.dart';
import '../services/content_store.dart';
import 'package:baraka30/services/interface_text.dart';
import '../services/offline_books.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'edition_page.dart';

class MadaniPage extends StatefulWidget {
  final int number;
  final String? playing;
  final Set<String> highlights;
  final ValueChanged<String> options;
  final bool zoom;
  final Widget Function(Widget image)? onDecoded;
  const MadaniPage({
    super.key,
    required this.number,
    required this.options,
    required this.highlights,
    this.playing,
    this.zoom = false,
    this.onDecoded,
  });

  @override
  State<MadaniPage> createState() => _MadaniPageState();
}

typedef _Sheet = ({double ratio, Uint8List bytes, List<VerseRegion> regions});

class _MadaniPageState extends State<MadaniPage> {
  static Map<String, dynamic>? _index;
  static Future<Map<String, dynamic>>? _loadingIndex;
  static Future<Map<String, dynamic>> loadIndex() => rootBundle
      .loadString('assets/madani/index.json')
      .then((raw) => jsonDecode(raw)['pages'] as Map<String, dynamic>);

  Future<_Sheet> _load(int page) async {
    final pages = _index ??= await (_loadingIndex ??= loadIndex());
    final row = pages['$page'] as List;
    final data = await OfflineBooks.load(
      'assets/madani/$page.png',
      pageHash: row[2] as String,
    );
    final bytes = Uint8List.sublistView(data);
    if (data.getUint32(16) != row[0] || data.getUint32(20) != row[1]) {
      throw const FormatException('Page integrity check failed');
    }
    final int width = row[0], height = row[1];
    final regions = <VerseRegion>[
      for (final r in row[3] as List)
        VerseRegion(
          '${r[0]}:${r[1]}',
          Rect.fromLTRB(
            r[2] / width,
            r[3] / height,
            r[4] / width,
            r[5] / height,
          ),
        ),
    ];
    return (bytes: bytes, ratio: width / height, regions: regions);
  }

  late Future<_Sheet> _pending = _load(widget.number);
  bool _decodeFailed = false;

  @override
  void didUpdateWidget(MadaniPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.number != widget.number) {
      _decodeFailed = false;
      _pending = _load(widget.number);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<_Sheet>(
    future: _pending,
    builder: (context, snapshot) {
      if (compactEdition && (snapshot.hasError || _decodeFailed)) {
        final groups = Quran.getSurahVersesInPageAsList(widget.number);
        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            TextButton.icon(
              icon: const Icon(Icons.download_outlined),
              label: Text('Download printed page ${widget.number}'),
              onPressed: () => setState(() {
                _decodeFailed = false;
                _pending = _load(widget.number);
              }),
            ),
            for (final group in groups)
              for (final verse in group.verses.values)
                ListTile(
                  onTap: () => widget.options(
                    '${group.surahNumber}:${verse.verseNumber}',
                  ),
                  title: Text(
                    verse.text,
                    textDirection: TextDirection.rtl,
                    style: const TextStyle(
                      fontFamily: 'Uthmanic',
                      fontSize: 26,
                      height: 1.8,
                    ),
                  ),
                  subtitle: Text('${group.surahNumber}:${verse.verseNumber}'),
                ),
          ],
        );
      }
      if (snapshot.hasError || _decodeFailed) {
        return Center(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  interfaceText(
                    context,
                    "Could not open page {v0}. Check your offline books or try again.",
                    [widget.number],
                  ),
                  textAlign: TextAlign.center,
                ),
                TextButton(
                  onPressed: () => setState(() {
                    _decodeFailed = false;
                    _index = null;
                    _loadingIndex = null;
                    _pending = _load(widget.number);
                  }),
                  child: Text(interfaceText(context, "Retry")),
                ),
              ],
            ),
          ),
        );
      }
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: Icon(Icons.menu_book_outlined));
      }
      final sheet = snapshot.requireData;
      final request = _pending;
      return EditionPage(
        edition: 'Madani 1405',
        number: widget.number,
        aspectRatio: sheet.ratio,
        regions: sheet.regions,
        options: widget.options,
        zoom: widget.zoom,
        highlighted: widget.playing,
        highlights: widget.highlights,
        artwork: ColoredBox(
          color: Colors.white,
          child: Image.memory(
            sheet.bytes,
            errorBuilder: (_, _, _) {
              // Replace the entire page so an invisible verse cannot be tapped.
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && request == _pending) {
                  setState(() => _decodeFailed = true);
                }
              });
              return const SizedBox.shrink();
            },
            frameBuilder: widget.onDecoded == null
                ? null
                : (_, image, frame, _) =>
                      frame == null ? image : widget.onDecoded!(image),
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
            semanticLabel: interfaceText(context, "Madani 1405 · {v0}", [
              widget.number,
            ]),
          ),
        ),
      );
    },
  );
}
