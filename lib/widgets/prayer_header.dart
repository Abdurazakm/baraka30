import 'package:baraka30/services/interface_text.dart';
import 'package:flutter/material.dart';
import '../services/prayer_schedule.dart';
import '../screens/azkar_screen.dart' show words;
import 'solar_path.dart';

class PrayerHeader extends StatelessWidget {
  const PrayerHeader({
    super.key,
    required this.city,
    required this.pick,
    required this.daylight,
    required this.now,
    required this.active,
    required this.clock,
    required this.title,
    required this.subtitle,
    required this.countdown,
    required this.today,
    required this.status,
  });

  final String city, title, subtitle;
  final String? countdown, status;
  final VoidCallback pick;
  final Daylight? daylight;
  final DateTime now;
  final bool active, today;
  final String Function(DateTime) clock;

  @override
  Widget build(BuildContext context) {
    String t(String en, String am) => words(context, en, am);
    final day = daylight;
    final position = today ? day?.fraction(now) : null;
    final night = day != null && today && position == null;
    final warmth = position == null
        ? 0.0
        : ((position - .5).abs() * 3.6 - .8).clamp(0.0, 1.0);
    final top = night
        ? const Color(0xff101d43)
        : Color.lerp(const Color(0xff113974), const Color(0xff332461), warmth)!;
    final middle = night
        ? const Color(0xff1e3064)
        : Color.lerp(const Color(0xff20589a), const Color(0xff543779), warmth)!;
    final bottom = night ? const Color(0xff131f46) : const Color(0xff193663);
    const soft = Color(0xffdceaff);
    const caption = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w500,
      color: soft,
    );
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(subtitle, style: caption),
        const SizedBox(height: 2),
        Text(
          title,
          style: const TextStyle(
            fontSize: 25,
            height: 1.18,
            letterSpacing: -.4,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
    final remaining = DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0x26ffffff),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x47ffffff)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Text(
          countdown ?? '',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ),
    );
    Widget marker(
      String name,
      String value, {
      bool end = false,
      bool center = false,
    }) {
      return Expanded(
        child: Column(
          crossAxisAlignment: center
              ? CrossAxisAlignment.center
              : end
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            Text(name, style: caption),
            Text(
              value,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              textAlign: center
                  ? TextAlign.center
                  : end
                  ? TextAlign.end
                  : TextAlign.start,
            ),
          ],
        ),
      );
    }

    final large = MediaQuery.textScalerOf(context).scale(14) > 18;
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: DefaultTextStyle(
        style: const TextStyle(
          color: Colors.white,
          fontFamily: 'Roboto',
          height: 1.3,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [top, middle],
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 5, 18, 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: pick,
                        borderRadius: BorderRadius.circular(12),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.place_outlined,
                                size: 19,
                                color: soft,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  city,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.expand_more,
                                color: soft,
                                size: 20,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const Divider(height: 1, color: Color(0x3dffffff)),
                    const SizedBox(height: 13),
                    if (countdown == null)
                      info
                    else
                      LayoutBuilder(
                        builder: (_, box) => large || box.maxWidth < 303
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  info,
                                  const SizedBox(height: 8),
                                  remaining,
                                ],
                              )
                            : Row(
                                children: [
                                  Expanded(child: info),
                                  const SizedBox(width: 8),
                                  ConstrainedBox(
                                    constraints: BoxConstraints(
                                      maxWidth: box.maxWidth * .4,
                                    ),
                                    child: remaining,
                                  ),
                                ],
                              ),
                      ),
                    const SizedBox(height: 5),
                  ],
                ),
              ),
            ),
            ColoredBox(
              color: middle,
              child: SolarPath(
                key: ValueKey((day?.sunrise, city, today)),
                fraction: position,
                night: night,
                active: active,
                twilight: warmth,
                label: day == null
                    ? t('Sky illustration', 'ሰማይ')
                    : !today
                    ? t('Daylight', 'የቀን ብርሃን')
                    : night
                    ? t('Sun below the horizon', 'ፀሐይ ከአድማስ በታች ናት')
                    : t(
                        interfaceText(context, "{v0}% of daylight elapsed", [
                          (position! * 100).floor(),
                        ]),
                        'ከቀኑ ${(position * 100).floor()}% አልፏል',
                      ),
              ),
            ),
            ColoredBox(
              color: bottom,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
                child: day == null
                    ? Text(status ?? '', style: caption)
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          marker(t('Sunrise', 'ፀሐይ መውጫ'), clock(day.sunrise)),
                          if (today &&
                              !large &&
                              MediaQuery.sizeOf(context).width >= 360)
                            marker(t('Now', 'አሁን'), clock(now), center: true),
                          marker(
                            t('Sunset', 'ፀሐይ መጥለቂያ'),
                            clock(day.sunset),
                            end: true,
                          ),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
