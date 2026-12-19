import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One local position per reader. No copied passages, search terms or log.
void readingFeedback(SharedPreferences prefs) {
  if (prefs.getBool('reading.feedback') == true) {
    HapticFeedback.selectionClick();
  }
}

/// The two library readers display one short chapter or report at a time.
/// Anchor to a paragraph and a fraction of its height so resizing text does
/// not send the reader to a different paragraph.
class PassageView extends StatefulWidget {
  const PassageView({
    required this.prefs,
    required this.positionKey,
    required this.passage,
    required this.before,
    required this.paragraphs,
    required this.after,
    required this.padding,
    this.restore = true,
    this.focus = false,
    this.save = true,
    super.key,
  });

  final SharedPreferences prefs;
  final String positionKey, passage;
  final List<Widget> before, paragraphs, after;
  final EdgeInsets padding;
  final bool restore, focus;

  /// Off for a passage opened from a citation, which is not the reader's place.
  final bool save;

  @override
  State<PassageView> createState() => _PassageViewState();
}

class _PassageViewState extends State<PassageView> {
  final _scroll = ScrollController(keepScrollOffset: false);
  late final _keys = List.generate(
    widget.paragraphs.length,
    (_) => GlobalKey(),
  );
  bool _jumping = false;

  @override
  void initState() {
    super.initState();
    if (widget.restore) {
      final saved = widget.prefs.getString(widget.positionKey)?.split('|');
      if (saved != null && saved.length == 3 && saved.first == widget.passage) {
        final index = int.tryParse(saved[1]);
        final fraction = double.tryParse(saved[2]);
        if (index != null &&
            index >= 0 &&
            index < _keys.length &&
            fraction != null &&
            fraction >= 0 &&
            fraction <= 1) {
          _restore(index, fraction);
        }
      }
    }
  }

  @override
  void didUpdateWidget(PassageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focus != widget.focus &&
        _scroll.hasClients &&
        _scroll.offset > 0) {
      final at = _position();
      if (at != null) _restore(at.$1, at.$2);
    }
  }

  double _top(RenderBox box) =>
      RenderAbstractViewport.of(box).getOffsetToReveal(box, 0).offset;

  (int, double)? _position() {
    if (!_scroll.hasClients || _scroll.offset <= 0) return null;
    for (final (i, key) in _keys.indexed) {
      final box = key.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize || box.size.height == 0) continue;
      final offset = _scroll.offset - _top(box);
      if (i == 0 && offset < -16) return null;
      if (offset < box.size.height) {
        return (i, (offset / box.size.height).clamp(0.0, 1.0));
      }
    }
    return _keys.isEmpty ? null : (_keys.length - 1, 0.0);
  }

  void _restore(int index, double fraction) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final box = _keys[index].currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) return;
      final offset = _top(box) + box.size.height * fraction;
      _jumping = true;
      _scroll.jumpTo(offset.clamp(0.0, _scroll.position.maxScrollExtent));
      _jumping = false;
    });
  }

  bool _save(ScrollEndNotification event) {
    if (event.depth != 0 || _jumping || !widget.save) return false;
    final at = _position();
    final prefs = widget.prefs;
    if (at == null) {
      if (prefs.containsKey(widget.positionKey)) {
        prefs.remove(widget.positionKey);
      }
    } else {
      prefs.setString(
        widget.positionKey,
        '${widget.passage}|${at.$1}|${at.$2.toStringAsFixed(4)}',
      );
    }
    return false;
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollEndNotification>(
        onNotification: _save,
        child: SingleChildScrollView(
          controller: _scroll,
          padding: widget.padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...widget.before,
              for (final (i, paragraph) in widget.paragraphs.indexed)
                KeyedSubtree(key: _keys[i], child: paragraph),
              ...widget.after,
            ],
          ),
        ),
      );
}
