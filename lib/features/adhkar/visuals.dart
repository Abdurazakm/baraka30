import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'data/library.dart';

const _symbols = <String, IconData>{
  'bed': Icons.bed_rounded,
  'wb_sunny': Icons.wb_sunny_rounded,
  'checkroom': Icons.checkroom_rounded,
  'person': Icons.person_rounded,
  'auto_awesome': Icons.auto_awesome_rounded,
  'favorite': Icons.favorite_rounded,
  'remove_circle': Icons.remove_circle_rounded,
  'login': Icons.login_rounded,
  'logout': Icons.logout_rounded,
  'water_drop': Icons.water_drop_rounded,
  'pan_tool': Icons.pan_tool_rounded,
  'done': Icons.done_rounded,
  'home': Icons.home_rounded,
  'mosque': Icons.mosque_rounded,
  'directions_walk': Icons.directions_walk_rounded,
  'volume_up': Icons.volume_up_rounded,
  'south_east': Icons.south_east_rounded,
  'north': Icons.north_rounded,
  'south': Icons.south_rounded,
  'pause': Icons.pause_rounded,
  'menu_book': Icons.menu_book_rounded,
  'touch_app': Icons.touch_app_rounded,
  'schedule': Icons.schedule_rounded,
  'signpost': Icons.signpost_rounded,
  'nightlight': Icons.nightlight_rounded,
  'wb_twilight': Icons.wb_twilight_rounded,
  'nights_stay': Icons.nights_stay_rounded,
  'shield': Icons.shield_rounded,
  'thunderstorm': Icons.thunderstorm_rounded,
  'cloud': Icons.cloud_rounded,
  'waves': Icons.waves_rounded,
  'groups': Icons.groups_rounded,
  'balance': Icons.balance_rounded,
  'help_outline': Icons.help_outline_rounded,
  'account_balance_wallet': Icons.account_balance_wallet_rounded,
  'check_circle': Icons.check_circle_rounded,
  'hearing': Icons.hearing_rounded,
  'landscape': Icons.landscape_rounded,
  'flag': Icons.flag_rounded,
  'refresh': Icons.refresh_rounded,
  'child_friendly': Icons.child_friendly_rounded,
  'child_care': Icons.child_care_rounded,
  'local_hospital': Icons.local_hospital_rounded,
  'star': Icons.star_rounded,
  'medical_services': Icons.medical_services_rounded,
  'record_voice_over': Icons.record_voice_over_rounded,
  'visibility_off': Icons.visibility_off_rounded,
  'local_florist': Icons.local_florist_rounded,
  'volunteer_activism': Icons.volunteer_activism_rounded,
  'air': Icons.air_rounded,
  'eco': Icons.eco_rounded,
  'bolt': Icons.bolt_rounded,
  'filter_vintage': Icons.filter_vintage_rounded,
  'umbrella': Icons.umbrella_rounded,
  'visibility': Icons.visibility_rounded,
  'restaurant': Icons.restaurant_rounded,
  'chat': Icons.chat_rounded,
  'park': Icons.park_rounded,
  'grass': Icons.grass_rounded,
  'masks': Icons.masks_rounded,
  'reply': Icons.reply_rounded,
  'celebration': Icons.celebration_rounded,
  'lock': Icons.lock_rounded,
  'local_fire_department': Icons.local_fire_department_rounded,
  'redeem': Icons.redeem_rounded,
  'warning_amber': Icons.warning_amber_rounded,
  'block': Icons.block_rounded,
  'location_city': Icons.location_city_rounded,
  'storefront': Icons.storefront_rounded,
  'shopping_bag': Icons.shopping_bag_rounded,
  'build': Icons.build_rounded,
  'luggage': Icons.luggage_rounded,
  'waving_hand': Icons.waving_hand_rounded,
  'north_east': Icons.north_east_rounded,
  'newspaper': Icons.newspaper_rounded,
  'agriculture': Icons.agriculture_rounded,
  'pets': Icons.pets_rounded,
  'healing': Icons.healing_rounded,
  'diamond': Icons.diamond_rounded,
  'explore': Icons.explore_rounded,
  'swap_horiz': Icons.swap_horiz_rounded,
  'view_column': Icons.view_column_rounded,
  'priority_high': Icons.priority_high_rounded,
  'anchor': Icons.anchor_rounded,
  'health_and_safety': Icons.health_and_safety_rounded,
};

class CategoryVisualConfig {
  final AdhkarCategory category;
  final Color sky, hill, ink;
  const CategoryVisualConfig(this.category, this.sky, this.hill, this.ink);
  String get path => category.image;
}

class AdhkarVisualMapper {
  static Future<Set<String>>? _assets;
  static Future<Set<String>> get images => _assets ??= _loadImages();

  static Future<Set<String>> _loadImages() async {
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      return manifest.listAssets().toSet();
    } catch (_) {
      // Decorative scenes have a painted fallback even without a manifest.
      return const {};
    }
  }

  static CategoryVisualConfig resolve(AdhkarCategory c) {
    final palette = switch (c.id) {
      1 || 133 || 103 || 68 => (0xffffedc8, 0xffeda062, 0xff793d2f),
      27 ||
      28 ||
      29 ||
      30 ||
      31 ||
      32 ||
      33 ||
      67 ||
      111 ||
      134 => (0xff444682, 0xff8888bc, 0xff242443),
      6 ||
      7 ||
      8 ||
      9 ||
      61 ||
      62 ||
      63 ||
      64 ||
      65 ||
      66 ||
      72 ||
      135 => (0xffdaefff, 0xff79b6d5, 0xff184964),
      _ => switch (c.group) {
        'Prayer' => (0xffc9f0e7, 0xff72bbaa, 0xff134f53),
        'Protection' => (0xffeee4ff, 0xffae96d9, 0xff513c75),
        'Home & food' => (0xffffe2cc, 0xffed9a73, 0xff803a32),
        'Travel & nature' => (0xffd9f1fc, 0xff83bfac, 0xff245569),
        _ => (0xffffe5ea, 0xffdd91a0, 0xff793754),
      },
    };
    return CategoryVisualConfig(
      c,
      Color(palette.$1),
      Color(palette.$2),
      Color(palette.$3),
    );
  }
}

class AdhkarScene extends StatelessWidget {
  final AdhkarCategory category;
  const AdhkarScene(this.category, {super.key});
  @override
  Widget build(BuildContext context) {
    final v = AdhkarVisualMapper.resolve(category);
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [v.sky, Color.lerp(v.sky, v.hill, .46)!],
          ),
        ),
        child: FutureBuilder<Set<String>>(
          future: AdhkarVisualMapper.images,
          builder: (context, snapshot) {
            final fallback = CustomPaint(
              painter: _Scene(v),
              child: const SizedBox.expand(),
            );
            return snapshot.data?.contains(v.path) == true
                ? Image.asset(
                    v.path,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => fallback,
                  )
                : fallback;
          },
        ),
      ),
    );
  }
}

class _Scene extends CustomPainter {
  final CategoryVisualConfig v;
  const _Scene(this.v);
  @override
  bool shouldRepaint(_Scene old) => old.v.category.id != v.category.id;
  @override
  void paint(Canvas c, Size size) {
    c.clipRect(Offset.zero & size);
    final k = math.min(size.width / 152, size.height / 100);
    c.translate((size.width - 152 * k) / 2, (size.height - 100 * k) / 2);
    c.scale(k);
    final ink = v.ink, hill = v.hill;
    const cream = Color(0xfffffbec),
        gold = Color(0xffffc96d),
        leaf = Color(0xff34877e),
        coral = Color(0xffeb8259);
    final p = Paint();
    void dot(double x, double y, double r, Color color) =>
        c.drawCircle(Offset(x, y), r, p..color = color);
    void box(double x, double y, double w, double h, double r, Color color) =>
        c.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, w, h),
            Radius.circular(r),
          ),
          p..color = color,
        );
    void oval(double x, double y, double w, double h, Color color) =>
        c.drawOval(
          Rect.fromCenter(center: Offset(x, y), width: w, height: h),
          p..color = color,
        );
    void glyph(String id, double x, double y, double sz, Color color) {
      final icon = _symbols[id]!;
      final t = TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: String.fromCharCode(icon.codePoint),
          style: TextStyle(
            fontFamily: icon.fontFamily,
            package: icon.fontPackage,
            fontSize: sz,
            color: color,
          ),
        ),
      )..layout();
      t.paint(c, Offset(x - t.width / 2, y - t.height / 2));
    }

    final a = v.category;
    final night = v.sky.computeLuminance() < .3;
    dot(39, 31, 17, night ? cream : gold);
    if (night) dot(46, 26, 15, v.sky);
    for (final z in [
      const Offset(15, 46),
      const Offset(84, 14),
      const Offset(132, 37),
      const Offset(57, 18),
    ]) {
      box(z.dx - 3, z.dy - 1, 6, 2, 1, cream);
      box(z.dx - 1, z.dy - 3, 2, 6, 1, cream);
    }
    oval(22, 105, 300, 92, hill.withValues(alpha: .52));
    oval(154, 100, 260, 70, hill);
    if (a.id == 133 || a.id == 134) {
      // Dawn gardens and the quiet evening skyline.
      if (a.id == 133) {
        for (final x in [53.0, 78.0, 105.0, 116.0]) {
          final y = x == 105 ? 42.0 : 57.0;
          box(x - 2, y, 4, 30, 2, ink);
          oval(x, y, 17, x == 105 ? 43 : 30, x == 78 ? leaf : ink);
          box(x - 1, y - 5, 2, 18, 1, cream.withValues(alpha: .45));
        }
        for (final x in [72.0, 87.0, 101.0]) {
          final y = x == 87 ? 19.0 : 27.0;
          c.drawPath(
            Path()
              ..moveTo(x - 6, y)
              ..quadraticBezierTo(x - 3, y - 1, x, y + 2)
              ..quadraticBezierTo(x + 4, y - 1, x + 6, y)
              ..lineTo(x, y + 5)
              ..close(),
            p..color = ink,
          );
        }
      } else {
        dot(87, 56, 19, ink);
        box(86, 28, 2, 12, 1, gold);
        for (final x in [55.0, 113.0]) {
          box(x, 33, 9, 52, 3, ink);
          dot(x + 4.5, 32, 5, gold);
          box(x - 2, 41, 13, 3, 1, cream);
        }
        box(64, 56, 45, 30, 2, ink);
        for (int j = 0; j < 3; j++) {
          box(71 + j * 12, 60, 7, 17, 4, gold);
        }
        for (final x in [15.0, 34.0, 136.0]) {
          box(x - 9, 56, 18, 33, 3, ink);
          box(x - 4, 61, 5, 7, 1, gold);
        }
      }
      oval(65, 105, 343, 55, ink);
      oval(27, 111, 187, 66, a.id == 133 ? leaf : hill);
      return;
    }
    oval(76, 85, 94, 10, ink.withValues(alpha: .17));
    switch (a.scene) {
      case 'mirror':
        box(69, 66, 10, 21, 4, ink);
        box(49, 82, 50, 5, 2, ink);
        oval(74, 45, 59, 68, ink);
        oval(74, 45, 51, 60, cream);
        oval(74, 45, 45, 54, hill);
        c.save();
        c.translate(64, 47);
        c.rotate(.5);
        box(-3, -20, 6, 30, 3, cream);
        box(7, -20, 3, 22, 2, cream);
        c.restore();
      case 'checkroom':
        if (a.id == 4) {
          box(41, 42, 65, 40, 4, coral);
          box(37, 36, 73, 11, 4, cream);
          box(69, 36, 10, 46, 1, gold);
          oval(64, 31, 20, 12, leaf);
          oval(84, 31, 20, 12, leaf);
          dot(74, 34, 6, gold);
        } else if (a.id == 5) {
          box(42, 62, 67, 19, 5, ink);
          box(47, 47, 56, 16, 5, cream);
          box(51, 34, 48, 14, 6, leaf);
          box(68, 34, 11, 14, 1, gold);
          box(71, 47, 11, 16, 1, coral);
        } else {
          c.drawPath(
            Path()
              ..moveTo(40, 39)
              ..lineTo(60, 25)
              ..lineTo(88, 25)
              ..lineTo(108, 39)
              ..lineTo(98, 53)
              ..lineTo(92, 50)
              ..lineTo(92, 80)
              ..lineTo(56, 80)
              ..lineTo(56, 50)
              ..lineTo(50, 53)
              ..close(),
            p..color = a.id == 2 ? leaf : ink,
          );
          c.drawArc(
            const Rect.fromLTWH(64, 15, 20, 20),
            0,
            math.pi,
            true,
            p..color = cream,
          );
          if (a.id == 2) {
            for (int i = 0; i < 3; i++) {
              dot(74, 43 + i * 9, 2, cream);
            }
          } else {
            box(79, 42, 10, 9, 2, gold);
            box(56, 72, 36, 3, 1, cream);
          }
        }
      case 'meal':
        box(24, 67, 103, 10, 5, ink);
        box(33, 76, 7, 12, 2, ink);
        box(111, 76, 7, 12, 2, ink);
        oval(75, 63, 68, 16, cream);
        oval(75, 62, 50, 11, hill);
        if (a.id != 70) {
          for (int j = 0; j < 4; j++) {
            dot(56 + j * 12, 56 - j % 2 * 6, 9, [leaf, coral, gold, leaf][j]);
          }
          oval(71, 55, 19, 13, cream);
          dot(72, 55, 5, gold);
        }
        box(28, 46, 12, 20, 4, cream);
        box(30, 51, 8, 13, 2, const Color(0xff83cbea));
      case 'glass':
        box(53, 29, 45, 54, 9, ink);
        box(56, 32, 39, 48, 7, cream);
        box(58, 44, 35, 34, 6, a.id == 135 ? const Color(0xfff9e5b8) : hill);
        oval(75, 44, 35, 7, Colors.white);
        box(62, 48, 4, 22, 2, Colors.white);
        box(32, 60, 32, 19, 9, coral);
        box(44, 54, 26, 9, 5, coral);
      case 'wash':
      case 'home':
      case 'mosque':
        if (a.scene == 'mosque') {
          dot(73, 44, 23, leaf);
          box(72, 14, 3, 14, 1, gold);
          box(35, 33, 11, 49, 3, cream);
          dot(40, 32, 6, leaf);
          box(33, 46, 15, 4, 2, gold);
        } else if (a.scene == 'home') {
          c.drawPath(
            Path()
              ..moveTo(33, 42)
              ..lineTo(73, 14)
              ..lineTo(113, 42)
              ..close(),
            p..color = coral,
          );
        }
        box(44, 40, 59, 43, 3, cream);
        box(59, 48, 28, 36, 12, ink);
        box(59, 65, 28, 18, 0, ink);
        if (a.scene == 'wash') {
          glyph('water_drop', 73, 63, 23, hill);
        } else {
          box(62, 58, 12, 24, 2, hill);
          dot(70, 69, 1.7, gold);
        }
        if (a.accent == 'login' || a.accent == 'logout') {
          final entering = a.accent == 'login';
          c.save();
          c.translate(entering ? 35 : 109, 69);
          glyph(entering ? 'login' : 'logout', 0, 0, 28, ink);
          c.restore();
        }
      case 'mat':
        box(42, 24, 65, 57, 4, ink);
        box(46, 28, 57, 49, 3, gold);
        box(49, 31, 51, 43, 3, leaf);
        for (int j = 0; j < 9; j++) {
          box(44 + j * 7, 80, 3, 6, 1, cream);
        }
        dot(74, 46, 12, cream);
        box(62, 45, 24, 20, 1, cream);
        if (a.id == 19 || a.id == 21) {
          dot(55, 65, 7, ink);
          box(62, 58, 30, 10, 5, ink);
          box(80, 49, 13, 19, 6, ink);
          box(85, 63, 18, 6, 3, ink);
        } else {
          glyph(a.accent, 74, 51, 19, ink);
        }
      case 'car':
        c.drawPath(
          Path()
            ..moveTo(72, 60)
            ..lineTo(83, 60)
            ..lineTo(140, 107)
            ..lineTo(14, 107)
            ..close(),
          p..color = ink,
        );
        box(75, 83, 4, 11, 2, cream);
        box(51, 39, 47, 31, 10, coral);
        box(56, 43, 37, 17, 4, cream);
        box(40, 54, 70, 23, 8, coral);
        for (final x in [52.0, 97.0]) {
          dot(x, 75, 8, ink);
          dot(x, 75, 3, cream);
          dot(x, 62, 4, gold);
        }
      case 'bed':
        box(30, 44, 8, 42, 4, ink);
        box(38, 69, 82, 10, 3, ink);
        box(113, 60, 7, 26, 3, ink);
        box(38, 54, 75, 15, 7, cream);
        box(54, 48, 59, 21, 6, night ? hill : coral);
        box(58, 48, 7, 21, 2, gold);
      case 'beads':
        for (int j = 0; j < 20; j++) {
          final t = j * math.pi / 10;
          dot(
            73 + 31 * math.sin(t),
            54 + 24 * math.cos(t),
            5,
            j % 5 == 0 ? gold : ink,
          );
        }
        box(72, 76, 5, 14, 2, gold);
      case 'cloud':
        glyph('cloud', 72, 47, 70, cream);
        for (int j = 0; j < 5; j++) {
          if (a.id == 62) {
            glyph('bolt', 73, 68, 31, gold);
            break;
          }
          if (a.id != 65) {
            box(51 + j * 11, 68 + j % 2 * 5, 3, a.id == 66 ? 14 : 8, 2, ink);
          }
        }
      default:
        dot(72, 54, 29, cream);
        glyph(a.scene, 72, 54, 45, ink);
    }
    dot(113, 31, 17, ink.withValues(alpha: .16));
    dot(113, 29, 16, cream);
    glyph(a.accent, 113, 29, 21, ink);
  }
}
