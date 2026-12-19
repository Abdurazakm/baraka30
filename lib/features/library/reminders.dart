import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/app_errors.dart';
import '../../services/interface_text.dart';
import '../../services/notification_service.dart';
import '../../widgets/recovery.dart';
import 'catalog.dart';
import 'files.dart';
import 'hub.dart';
import 'reader.dart';
import 'store.dart';
import 'subjects.dart';
import 'widgets.dart';

/// Optional daily reading reminders, one for each area. Delivery belongs to
/// this device, so it is never part of a backup.
class LibraryReminders {
  static const key = 'shelf.reminders';
  static const base = 7600;
  static const prefix = 'library/';

  static int id(LibraryArea area) => base + area.index;
  static String payload(LibraryArea area) => '$prefix${area.name}';

  static LibraryArea? areaOf(String payload) => payload.startsWith(prefix)
      ? LibraryArea.values.asNameMap()[payload.substring(prefix.length)]
      : null;

  /// Minutes after midnight for each enabled area.
  static Map<LibraryArea, int> read(SharedPreferences prefs) {
    try {
      final data = jsonDecode(prefs.getString(key) ?? '{}') as Map;
      final areas = LibraryArea.values.asNameMap();
      return {
        for (final e in data.entries)
          if (areas.containsKey(e.key) &&
              e.value is int &&
              e.value >= 0 &&
              e.value < 1440)
            areas[e.key]!: e.value as int,
      };
    } on Exception {
      return const {};
    } on TypeError {
      return const {};
    }
  }

  /// Save the choice only after Android has accepted the change.
  static Future<void> set(
    SharedPreferences prefs,
    LibraryCatalog catalog,
    LibraryArea area,
    int? minutes,
  ) async {
    final old = read(prefs);
    final next = {...old};
    if (minutes == null) {
      next.remove(area);
    } else {
      await request();
      next[area] = minutes;
    }
    await schedule(prefs, catalog, next);
    final saved = next.isEmpty
        ? await prefs.remove(key)
        : await prefs.setString(
            key,
            jsonEncode({for (final e in next.entries) e.key.name: e.value}),
          );
    if (!saved) {
      await schedule(prefs, catalog, old);
      throw StateError('Library reminder');
    }
  }

  /// Keep times correct after a restart, an update or a new time zone. An
  /// area with nothing left to read stops reminding.
  static Future<void> sync(SharedPreferences prefs) async {
    final times = read(prefs);
    if (times.isEmpty) return;
    await schedule(prefs, await LibraryCatalog.load(), times);
  }

  /// Replaced only by tests.
  static Future<void> Function() request =
      NotificationService.instance.requestAlarmNotificationAccess;

  static Future<void> schedule(
    SharedPreferences prefs,
    LibraryCatalog catalog,
    Map<LibraryArea, int> times,
  ) => NotificationService.instance.syncLibrary([
    for (final area in LibraryArea.values)
      (
        id: id(area),
        payload: payload(area),
        body: area == LibraryArea.essentials
            ? 'Your next lesson is ready when you are.'
            : 'Continue reading from where you left off.',
        time: times[area] == null || catalog.inArea(area).isEmpty
            ? null
            : TimeOfDay(hour: times[area]! ~/ 60, minute: times[area]! % 60),
      ),
  ]);
}

/// Offered only where there is something published to return to.
class LibraryReminderTile extends StatefulWidget {
  const LibraryReminderTile({
    super.key,
    required this.shelf,
    required this.files,
    required this.area,
  });
  final LibraryShelf shelf;
  final LibraryFiles files;
  final LibraryArea area;
  @override
  State<LibraryReminderTile> createState() => _LibraryReminderTileState();
}

class _LibraryReminderTileState extends State<LibraryReminderTile> {
  bool busy = false;

  Future<void> change(int? minutes) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await LibraryReminders.set(
        widget.shelf.prefs,
        widget.files.catalog,
        widget.area,
        minutes,
      );
    } catch (error) {
      if (mounted) {
        showProblem(
          context,
          AppProblem.from(
            error,
            fallback: minutes == null
                ? AppProblem.storage
                : AppProblem.permission,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> pick(int current) async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
    );
    if (time != null && mounted) await change(time.hour * 60 + time.minute);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.files.catalog.inArea(widget.area).isEmpty) {
      return const SizedBox.shrink();
    }
    final minutes = LibraryReminders.read(widget.shelf.prefs)[widget.area];
    final lesson = widget.area == LibraryArea.essentials;
    return Card(
      child: Column(
        children: [
          SwitchListTile(
            key: const ValueKey('library-reminder'),
            secondary: const Icon(Icons.notifications_none),
            title: Text(
              interfaceText(
                context,
                lesson ? 'Daily learning reminder' : 'Daily reading reminder',
              ),
            ),
            value: minutes != null,
            onChanged: busy ? null : (on) => change(on ? 20 * 60 : null),
          ),
          if (minutes != null)
            ListTile(
              leading: const Icon(Icons.schedule),
              title: Text(interfaceText(context, 'Change time')),
              trailing: Text(
                TimeOfDay(
                  hour: minutes ~/ 60,
                  minute: minutes % 60,
                ).format(context),
              ),
              onTap: busy ? null : () => pick(minutes),
            ),
        ],
      ),
    );
  }
}

/// Where a reminder leads: the last book at its saved passage, or the next
/// lesson. A missing download keeps the destination and offers to fetch it.
class LibraryResume extends StatelessWidget {
  const LibraryResume(this.area, {super.key});
  final LibraryArea area;

  @override
  Widget build(BuildContext context) => LibraryLoader(
    title: area.label,
    builder: (context, shelf, files) => _Resume(area, shelf, files),
  );
}

class _Resume extends StatefulWidget {
  const _Resume(this.area, this.shelf, this.files);
  final LibraryArea area;
  final LibraryShelf shelf;
  final LibraryFiles files;
  @override
  State<_Resume> createState() => _ResumeState();
}

class _ResumeState extends State<_Resume> {
  Future<(LibraryEdition, LibraryChapter)?>? target;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Decide once, so saving a place cannot replace the open book.
    target ??= find(interfaceCode(context));
  }

  Future<(LibraryEdition, LibraryChapter)?> find(String interface) async {
    final shelf = widget.shelf, files = widget.files;
    final edition =
        shelf.latest(files.catalog, widget.area) ??
        shelf.preferred(
          files.catalog,
          widget.area,
          shelf.language(widget.area, interface),
        );
    if (edition == null) return null;
    return (
      edition,
      widget.area == LibraryArea.essentials
          ? await nextLesson(shelf, files, edition)
          : shelf.start(edition),
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: target,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      final found = snapshot.data;
      // A withdrawn book or a damaged record opens the area instead.
      if (found == null) {
        return libraryArea(widget.area, widget.shelf, widget.files);
      }
      return LibraryReader(
        shelf: widget.shelf,
        files: widget.files,
        edition: found.$1,
        chapter: found.$2.id,
      );
    },
  );
}

/// The next lesson, or one already on this device when there is no
/// connection to fetch it.
Future<LibraryChapter> nextLesson(
  LibraryShelf shelf,
  LibraryFiles files,
  LibraryEdition edition,
) async {
  final next = shelf.start(edition);
  if (await files.local(next.file) != null) return next;
  try {
    await files.chapter(edition, next);
    return next;
  } catch (_) {
    final done = shelf.record(edition.id).done;
    for (final c in edition.chapters) {
      if (!done.containsKey(c.id) && await files.local(c.file) != null) {
        return c;
      }
    }
    return next;
  }
}
