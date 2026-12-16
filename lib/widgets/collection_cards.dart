import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'app_tool.dart';

/// Reading destinations share the same labels, artwork and actions on Home
/// and in search. Keep the artwork clear of the text in both directions.
class CollectionCards extends StatelessWidget {
  const CollectionCards({super.key, required this.tools, this.onOpen});
  final List<AppTool> tools;
  final ValueChanged<AppTool>? onOpen;

  @override
  Widget build(BuildContext context) {
    if (tools.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(18) / 18;
        final stack = tools.length > 1 && box.maxWidth < 310 * scale;
        return Flex(
          direction: stack ? Axis.vertical : Axis.horizontal,
          crossAxisAlignment: stack
              ? CrossAxisAlignment.stretch
              : CrossAxisAlignment.center,
          children: [
            for (final (i, tool) in tools.indexed) ...[
              if (i > 0) const SizedBox(width: 10, height: 10),
              if (stack)
                _card(context, tool)
              else
                Expanded(child: _card(context, tool)),
            ],
          ],
        );
      },
    );
  }

  Widget _card(BuildContext context, AppTool tool) {
    final info = tool.collection!;
    final books = tool.id == 'hadith';
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final text = Theme.of(context).textTheme;
    final radius = BorderRadius.circular(19);
    return Semantics(
      button: true,
      child: Material(
        key: ValueKey(tool.shortcutId),
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
              colors: books
                  ? const [Color(0xff103e46), Color(0xff0b7568)]
                  : const [Color(0xff282855), Color(0xff675388)],
            ),
          ),
          child: InkWell(
            onTap: onOpen == null ? tool.open : () => onOpen!(tool),
            child: LayoutBuilder(
              builder: (context, box) {
                final art = math.min(84.0, box.maxWidth * .39);
                final showArrow =
                    box.maxWidth >=
                    180 * MediaQuery.textScalerOf(context).scale(13) / 13;
                return Stack(
                  alignment: AlignmentDirectional.centerStart,
                  children: [
                    PositionedDirectional(
                      end: 0,
                      top: 0,
                      bottom: 0,
                      width: art,
                      child: ExcludeSemantics(
                        child: CustomPaint(painter: _Cover(books, rtl)),
                      ),
                    ),
                    Container(
                      constraints: const BoxConstraints(minHeight: 82),
                      padding: EdgeInsetsDirectional.fromSTEB(14, 12, art, 12),
                      alignment: AlignmentDirectional.centerStart,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            info.name,
                            style: text.titleMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 18,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Wrap(
                            spacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                info.detail,
                                style: text.labelMedium?.copyWith(
                                  color: const Color(0xffffe3af),
                                  fontSize: 13,
                                  height: 1.25,
                                ),
                              ),
                              if (showArrow)
                                const Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 15,
                                  color: Color(0xffffe3af),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _Cover extends CustomPainter {
  const _Cover(this.books, this.rtl);
  final bool books, rtl;
  static const gold = Color(0xffffda90);

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width / 74, size.height / 84);
    canvas.save();
    canvas.translate(
      rtl ? 74 * scale : size.width - 74 * scale,
      size.height - 84 * scale,
    );
    canvas.scale(rtl ? -scale : scale, scale);
    final fill = Paint();
    final line = Paint()
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    void star(double x, double y, double r) {
      line
        ..color = gold
        ..strokeWidth = 1.3;
      canvas.drawLine(Offset(x - r, y), Offset(x + r, y), line);
      canvas.drawLine(Offset(x, y - r), Offset(x, y + r), line);
    }

    if (books) {
      for (final r in [23.0, 31.0, 39.0]) {
        canvas.drawCircle(
          const Offset(44, 47),
          r,
          line..color = const Color(0x30b2f3cf),
        );
      }
      star(10, 27, 2);
      star(50, 13, 3);
      void volume(double x, double height, double angle, Color color) {
        canvas.save();
        canvas.translate(x, 75);
        canvas.rotate(angle);
        final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(0, -height, 14, height),
          const Radius.circular(2.5),
        );
        canvas.drawRRect(rect, fill..color = color);
        canvas.drawRRect(
          rect,
          line
            ..color = gold
            ..strokeWidth = 1.1,
        );
        for (final y in [5.0, 8.0, height - 8, height - 5]) {
          canvas.drawLine(Offset(1, -y), Offset(13, -y), line);
        }
        canvas.translate(7, -height / 2);
        canvas.rotate(math.pi / 4);
        canvas.drawRect(
          const Rect.fromLTWH(-2.6, -2.6, 5.2, 5.2),
          fill..color = gold,
        );
        canvas.restore();
      }

      volume(6, 40, 0, const Color(0xff197567));
      volume(23, 54, 0, const Color(0xff132d3e));
      volume(54, 46, -.31, const Color(0xffa56039));
    } else {
      canvas.drawCircle(
        const Offset(45, 36),
        24,
        fill..color = const Color(0x28ffc387),
      );
      canvas.drawCircle(const Offset(45, 36), 16, fill..color = gold);
      star(14, 20, 2);
      star(26, 10, 1.5);
      canvas.drawPath(
        Path()
          ..moveTo(0, 73)
          ..lineTo(26, 39)
          ..lineTo(34, 46)
          ..lineTo(53, 34)
          ..lineTo(74, 51)
          ..lineTo(74, 84)
          ..close(),
        fill..color = const Color(0xffc68679),
      );
      canvas.drawPath(
        Path()
          ..moveTo(0, 75)
          ..quadraticBezierTo(19, 49, 39, 55)
          ..lineTo(74, 41)
          ..lineTo(74, 84)
          ..lineTo(0, 84)
          ..close(),
        fill..color = const Color(0xff7c506a),
      );
      canvas.drawPath(
        Path()
          ..moveTo(0, 84)
          ..quadraticBezierTo(18, 61, 46, 64)
          ..lineTo(74, 53)
          ..lineTo(74, 84)
          ..close(),
        fill..color = const Color(0xff342e59),
      );
      canvas.drawPath(
        Path()
          ..moveTo(47, 84)
          ..cubicTo(70, 72, 18, 72, 40, 58)
          ..cubicTo(25, 72, 86, 73, 61, 84)
          ..close(),
        fill..color = gold,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Cover oldDelegate) =>
      books != oldDelegate.books || rtl != oldDelegate.rtl;
}
