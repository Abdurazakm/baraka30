import 'package:baraka30/services/interface_text.dart';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'data/library.dart';
import 'reading_type.dart';

class DuaCardPage extends StatefulWidget {
  const DuaCardPage({super.key, required this.entry, required this.credit});
  final Entry entry;
  final String credit;
  @override
  State<DuaCardPage> createState() => _CardState();
}

class _CardState extends State<DuaCardPage> {
  final frame = GlobalKey();
  bool busy = false;
  int part = 0;
  late final items = widget.entry.items
      .where((x) => x.recitable && x.arabic.isNotEmpty)
      .toList();

  Future<void> share() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final boundary =
          frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(
        pixelRatio: math.min(
          1080 / boundary.size.width,
          4096 / boundary.size.height,
        ),
      );
      ByteData? bytes;
      try {
        bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      } finally {
        image.dispose();
      }
      if (bytes == null || !mounted) return;
      await const MethodChannel(
        'baraka30/reader',
      ).invokeMethod<void>('shareAdhkarCard', {
        'png': Uint8List.sublistView(bytes),
        'text':
            '${widget.entry.title}\n${widget.entry.reference}\n${widget.credit}\nBaraka internal preview · Independent review pending',
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              interfaceText(
                context,
                "Image sharing is unavailable here. Use Share entry for text.",
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final x = items[part];
    return Scaffold(
      appBar: AppBar(title: Text(interfaceText(context, "Dua card"))),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (items.length > 1)
                    Wrap(
                      spacing: 6,
                      children: [
                        for (int i = 0; i < items.length; i++)
                          ChoiceChip(
                            label: Text(
                              interfaceText(context, "Part {v0}", [i + 1]),
                            ),
                            selected: i == part,
                            onSelected: busy
                                ? null
                                : (_) => setState(() => part = i),
                          ),
                      ],
                    ),
                  const SizedBox(height: 10),
                  RepaintBoundary(
                    key: frame,
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xff103d44), Color(0xff112341)],
                        ),
                      ),
                      padding: const EdgeInsets.all(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 24,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: const Color(0x889ed0c0)),
                        ),
                        child: DefaultTextStyle(
                          style: const TextStyle(
                            color: Color(0xffdcece8),
                            fontSize: 14,
                            height: 1.5,
                          ),
                          textAlign: TextAlign.center,
                          child: Column(
                            children: [
                              const Icon(
                                Icons.auto_awesome_rounded,
                                color: Color(0xfff9d598),
                                size: 26,
                              ),
                              const SizedBox(height: 14),
                              Text(
                                widget.entry.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 17,
                                ),
                              ),
                              if (x.context.isNotEmpty) Text(x.context),
                              if (items.length > 1)
                                Text(
                                  interfaceText(context, "Part {v0} of {v1}", [
                                    part + 1,
                                    items.length,
                                  ]),
                                ),
                              const SizedBox(height: 18),
                              Text(
                                x.arabic,
                                textDirection: TextDirection.rtl,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontFamily: AdhkarType.naskh,
                                  fontFamilyFallback: [AdhkarType.amiri],
                                  fontSize: 29,
                                  height: 1.8,
                                  letterSpacing: 0,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 22),
                              Text(
                                widget.entry.reference,
                                style: const TextStyle(
                                  color: Color(0xffffdc9d),
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                widget.entry.id.startsWith('fh-')
                                    ? interfaceText(context, "Fitrahive · MIT")
                                    : interfaceText(
                                        context,
                                        "OpenDua.org v0.0.5 · Ihsan Labs at HDF · CC BY 4.0",
                                      ),
                                style: const TextStyle(fontSize: 12),
                              ),
                              Text(
                                interfaceText(
                                  context,
                                  "Baraka preview · Review pending",
                                ),
                                style: TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    interfaceText(
                      context,
                      "Only this Arabic passage and its source details appear on the card. Check the full entry for conditions and instructions.",
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton.icon(
            onPressed: busy ? null : share,
            icon: const Icon(Icons.ios_share),
            label: Text(
              busy
                  ? interfaceText(context, "Preparing…")
                  : interfaceText(context, "Share image"),
            ),
          ),
        ),
      ),
    );
  }
}
