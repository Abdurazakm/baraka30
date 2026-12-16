import 'package:flutter/material.dart';
import '../services/qibla_room.dart';
import '../widgets/prayer_mat.dart';
import 'azkar_screen.dart' show words;

class QiblaRooms extends StatefulWidget {
  const QiblaRooms({super.key, this.newTurn});
  final double? newTurn;
  @override
  State<QiblaRooms> createState() => _Rooms();
}

class _Rooms extends State<QiblaRooms> {
  static const gold = Color(0xffffd589);
  static const muted = Color(0xffc1d1e9);
  final name = TextEditingController(), landmark = TextEditingController();
  List<QiblaRoom>? rooms;
  QiblaRoom? selected;
  bool failed = false, busy = false;
  late bool creating = widget.newTurn != null;
  String t(String a, String b) => words(context, a, b);

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    name.dispose();
    landmark.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final data = await QiblaRoom.load();
      if (mounted) setState(() => rooms = data);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  void notice(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));
  Future<void> update(QiblaRoom? entry) async {
    if (busy || rooms == null) return;
    final next = [?entry, ...rooms!.where((r) => r != selected)];
    setState(() => busy = true);
    try {
      if (!await QiblaRoom.write(next)) throw StateError('Save failed');
      if (mounted) {
        setState(() {
          rooms = next;
          selected = entry;
          creating = false;
        });
      }
    } catch (_) {
      if (mounted) {
        notice(t('Could not save changes. Try again.', 'ለውጡን ማስቀመጥ አልተቻለም።'));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void save() {
    final label = name.text.trim(), mark = landmark.text.trim();
    if (label.isEmpty || mark.isEmpty) {
      notice(t('Enter a room and a landmark.', 'የክፍሉን ስምና ምልክቱን ያስገቡ።'));
      return;
    }
    if (rooms!.any((r) => r.name.toLowerCase() == label.toLowerCase())) {
      notice(t('Choose a different room name.', 'ሌላ የክፍል ስም ይምረጡ።'));
      return;
    }
    update(QiblaRoom(label, mark, widget.newTurn!));
  }

  Future<void> remove() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('Delete this guide?', 'ይህን መመሪያ ይሰርዙ?')),
        content: Text(selected!.name),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(t('Cancel', 'ሰርዝ')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(t('Delete', 'አስወግድ')),
          ),
        ],
      ),
    );
    if (mounted && ok == true) await update(null);
  }

  String direction(double turn) {
    final n = turn.abs().round();
    if (n == 0) return t('Straight ahead', 'ቀጥ ብለው');
    if (n == 180) return t('Directly behind you', 'በስተኋላዎ');
    return '$n° ${turn > 0 ? t('to the right', 'ወደ ቀኝ') : t('to the left', 'ወደ ግራ')}';
  }

  @override
  Widget build(BuildContext context) {
    final room = selected;
    final turn = creating ? widget.newTurn : room?.turn;
    final title = creating
        ? t('Save a room', 'ክፍል ያስቀምጡ')
        : t('My rooms', 'ክፍሎቼ');
    const heading = TextStyle(
      fontSize: 24,
      fontWeight: FontWeight.w700,
      color: gold,
    );
    const note = TextStyle(fontSize: 16, height: 1.45, color: muted);
    Widget text(String value) =>
        Text(value, style: note, textAlign: TextAlign.center);
    return Theme(
      data: ThemeData.dark(useMaterial3: true).copyWith(
        colorScheme: ColorScheme.fromSeed(
          seedColor: gold,
          brightness: Brightness.dark,
        ),
      ),
      child: PopScope(
        canPop: room == null && !busy,
        onPopInvokedWithResult: (popped, _) {
          if (!popped && !busy && room != null) setState(() => selected = null);
        },
        child: Scaffold(
          backgroundColor: const Color(0xff0a1932),
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            title: Text(title),
            centerTitle: true,
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 34),
                  children: [
                    if (failed) ...[
                      text(t('Could not load rooms.', 'ክፍሎችን መክፈት አልተቻለም።')),
                      OutlinedButton(
                        onPressed: () {
                          setState(() => failed = false);
                          load();
                        },
                        child: text(t('Retry', 'ደግመው ይሞክሩ')),
                      ),
                    ] else if (rooms == null)
                      const Center(child: CircularProgressIndicator())
                    else if (turn != null) ...[
                      if (room != null) ...[
                        Text(
                          room.name,
                          style: heading,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        text(
                          t(
                            'From the same prayer spot, point the top of your phone toward',
                            'ከዚያው የሶላት ቦታ የስልኩን ጫፍ ወደ',
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          room.landmark,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                      Center(
                        child: SizedBox(
                          width: creating ? 178 : 310,
                          child: PrayerMat(turn: turn),
                        ),
                      ),
                      Text(
                        direction(turn),
                        style: heading,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      if (creating) ...[
                        text(
                          t(
                            'Name the spot and the fixed landmark you just pointed at.',
                            'ያሉበትን ቦታና ያመለከቱትን ቋሚ ምልክት ይሰይሙ።',
                          ),
                        ),
                        const SizedBox(height: 18),
                        for (final field in [
                          (name, t('Room', 'ክፍል'), t('Bedroom', 'መኝታ ቤት')),
                          (
                            landmark,
                            t('Landmark', 'ምልክት'),
                            t('Left edge of the door', 'የበሩ ግራ ጠርዝ'),
                          ),
                        ]) ...[
                          TextField(
                            controller: field.$1,
                            maxLength: 52,
                            enabled: !busy,
                            textCapitalization: TextCapitalization.sentences,
                            textInputAction: field.$1 == name
                                ? TextInputAction.next
                                : TextInputAction.done,
                            decoration: InputDecoration(
                              labelText: field.$2,
                              hintText: field.$3,
                              counterText: '',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                        FilledButton(
                          onPressed: busy ? null : save,
                          child: Text(t('Save guide', 'መመሪያውን አስቀምጥ')),
                        ),
                        const SizedBox(height: 8),
                        text(
                          t(
                            'Only the labels and turn angle are saved on this device.',
                            'በዚህ ስልክ ላይ ስሞቹና የመዞሪያው አንግል ብቻ ይቀመጣሉ።',
                          ),
                        ),
                      ] else ...[
                        text(
                          t(
                            'Keep the phone still. Lay your mat parallel to the picture, facing the gold arrow.',
                            'ስልኩን ሳያንቀሳቅሱ ምንጣፉን እንደ ስዕሉ ወደ ወርቃማው ቀስት ያድርጉ።',
                          ),
                        ),
                        const SizedBox(height: 16),
                        text(
                          t(
                            'Saved estimate · No live tracking. Use only at the original spot.',
                            'የተቀመጠ ግምት በመጀመሪያው ቦታ ብቻ ይጠቀሙ።',
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextButton.icon(
                          onPressed: busy ? null : remove,
                          icon: const Icon(Icons.delete_outline),
                          label: Text(t('Delete guide', 'መመሪያውን አስወግድ')),
                        ),
                      ],
                    ] else if (rooms!.isEmpty) ...[
                      const SizedBox(height: 56),
                      const Icon(
                        Icons.meeting_room_outlined,
                        color: gold,
                        size: 58,
                      ),
                      const SizedBox(height: 18),
                      Text(
                        t('Remember a prayer spot', 'የሶላት ቦታ ያስታውሱ'),
                        style: heading,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      text(
                        t(
                          'In Prayer mat mode, point your phone at a fixed landmark and save the angle. Come back here to lay out your mat without using the sensors.',
                          'በሶላት ምንጣፍ ላይ ስልኩን ወደ ቋሚ ምልክት አዙረው አንግሉን ያስቀምጡ።',
                        ),
                      ),
                      const SizedBox(height: 22),
                      FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: Text(t('Open prayer mat', 'የሶላት ምንጣፍ ክፈት')),
                      ),
                    ] else ...[
                      text(
                        t(
                          'Choose your original prayer spot.',
                          'የመጀመሪያውን የሶላት ቦታ ይምረጡ።',
                        ),
                      ),
                      const SizedBox(height: 18),
                      for (final r in rooms!)
                        Card(
                          color: const Color(0xff172f50),
                          child: ListTile(
                            leading: const Icon(
                              Icons.meeting_room_outlined,
                              color: gold,
                            ),
                            title: Text(r.name),
                            subtitle: Text(
                              '${r.landmark} · ${direction(r.turn)}',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => setState(() => selected = r),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
