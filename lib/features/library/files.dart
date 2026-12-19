import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../../services/content_store.dart';
import 'catalog.dart';
import 'document.dart';
import 'subjects.dart';

/// A group of files a reader can save or remove together.
class LibraryPack {
  const LibraryPack(this.id, this.files, {this.chapters = const []});

  /// Everything needed to read [chapters] offline.
  factory LibraryPack.reading(String id, Iterable<LibraryChapter> chapters) =>
      LibraryPack(
        id,
        [for (final c in chapters) ...c.reading],
        chapters: [...chapters],
      );

  /// Every account of [subjects] in one language, or the whole area. A work
  /// that may not be divided is included complete.
  factory LibraryPack.collection(
    LibraryCatalog catalog,
    LibraryArea area,
    String language,
    String name, {
    Set<String>? subjects,
  }) => LibraryPack.reading('${area.name}/$language/$name', [
    for (final edition in catalog.choices(area, language))
      if (subjects == null ||
          !edition.uses.contains(LibraryUse.chapters) &&
              edition.subjects.any(subjects.contains))
        ...edition.chapters
      else if (edition.uses.contains(LibraryUse.chapters))
        ...edition.chapters.where((c) => c.subjects.any(subjects.contains)),
  ]);

  /// Narration is always its own choice.
  factory LibraryPack.audio(String id, Iterable<LibraryChapter> chapters) =>
      LibraryPack('$id/audio', [for (final c in chapters) ?c.audio?.file]);

  final String id;
  final List<LibraryFile> files;

  /// The chapters this pack holds. Empty for narration.
  final List<LibraryChapter> chapters;
  int get bytes => files.fold(0, (sum, f) => sum + f.bytes);
}

enum TransferState { idle, running, pausing, paused, failed, done }

/// A work that may only be fetched complete has not been saved yet.
class LibraryNotSaved implements Exception {
  const LibraryNotSaved();
}

/// Published files on this device. Checks, staged writes and resume all come
/// from the same store as the rest of Baraka's downloads.
class LibraryFiles extends ChangeNotifier {
  LibraryFiles(this.catalog, Directory root, http.Client client)
    : store = ContentStore(root, client, catalog.revision, {
        for (final edition in catalog.editions)
          for (final chapter in edition.chapters)
            for (final file in [
              ...chapter.reading,
              ...chapter.retired,
              ?chapter.audio?.file,
            ])
              file.path: file.item(edition.id),
      }) {
    for (final edition in catalog.editions) {
      for (final chapter in edition.chapters) {
        _editions[chapter.file.path] = edition;
      }
    }
  }

  final LibraryCatalog catalog;
  final ContentStore store;
  final _editions = <String, LibraryEdition>{};

  static Future<LibraryFiles>? _shared;
  static Future<LibraryFiles> open() => _shared ??=
      () async {
        final files = LibraryFiles(
          await LibraryCatalog.load(),
          await getApplicationSupportDirectory(),
          http.Client(),
        );
        await files.sweep();
        return files;
      }().catchError((Object error) {
        _shared = null;
        throw error;
      });

  /// Replaced only by tests.
  static set shared(LibraryFiles? value) =>
      _shared = value == null ? null : Future.value(value);

  /// Remove published files this version no longer lists: withdrawn works,
  /// replaced recordings and downloads that never finished.
  Future<void> sweep() async {
    String plain(String path) => path.replaceAll(r'\', '/');
    final root = Directory('${store.root.path}/library/library');
    final listed = {
      for (final item in store.items.values) plain(store.file(item).path),
    };
    try {
      if (!await root.exists()) return;
      await for (final entry in root.list(
        recursive: true,
        followLinks: false,
      )) {
        if (entry is File && !listed.contains(plain(entry.path))) {
          await entry.delete();
        }
      }
    } on FileSystemException {
      // Nothing unlisted can be opened. It is tried again next time.
    }
  }

  ContentItem _item(LibraryFile file) => store.items[file.path]!;

  /// Files whose contents have been verified since the app started.
  final _verified = <String>{};

  /// Grows whenever a file is saved or removed, so every list of downloads
  /// measures again.
  int get changes => _changes;
  int _changes = 0;
  void _changed() {
    _changes++;
    notifyListeners();
  }

  /// Bytes already on this device and verified, or null. A damaged copy is
  /// never shown, and it is removed so that it cannot be listed as saved.
  Future<Uint8List?> local(LibraryFile file) async {
    final item = store.items[file.path];
    if (item == null) return null;
    try {
      final target = store.file(item);
      if (!await target.exists()) return null;
      final bytes = await target.readAsBytes();
      if (await store.valid(item, bytes)) {
        _verified.add(file.path);
        return bytes;
      }
      _verified.remove(file.path);
      if (_active == null) {
        await target.delete();
        _changed();
      }
    } on FileSystemException {
      // Unreadable is the same as missing.
    }
    return null;
  }

  /// Whether one file is here. Text and pictures are verified once. A long
  /// recording is verified when it is played.
  Future<bool> _here(LibraryFile file) async {
    final target = store.file(_item(file));
    if (!await target.exists() || await target.length() != file.bytes) {
      return false;
    }
    return _verified.contains(file.path) ||
        file.path.endsWith('.mp3') ||
        await local(file) != null;
  }

  Future<bool> saved(Iterable<LibraryFile> files) async {
    for (final file in files) {
      if (!await _here(file)) return false;
    }
    return true;
  }

  Future<int> savedBytes(LibraryPack pack) async {
    var total = 0;
    for (final file in pack.files) {
      if (await _here(file)) total += file.bytes;
    }
    return total;
  }

  /// A verified saved copy, otherwise a new download.
  Future<Uint8List> _fetch(LibraryFile file) async {
    final here = await local(file);
    if (here != null) return here;
    final bytes = await store.read(file.path);
    _verified.add(file.path);
    _changed();
    return bytes;
  }

  /// Read a chapter. A verified saved copy never needs a connection. When a
  /// new revision cannot be fetched or opened, an approved earlier copy stays
  /// readable.
  Future<LibraryDocument> chapter(
    LibraryEdition edition,
    LibraryChapter chapter, {
    bool savedOnly = false,
  }) async {
    try {
      // Without permission to distribute chapters, only the complete work can
      // be fetched, so a chapter opens once that download is finished.
      final bytes = savedOnly || !edition.uses.contains(LibraryUse.chapters)
          ? await local(chapter.file)
          : await _fetch(chapter.file);
      if (bytes == null) throw const LibraryNotSaved();
      final document = LibraryDocument.parse(bytes, edition, chapter);
      await _retire(chapter);
      return document;
    } catch (_) {
      final old = await _earlier(edition, chapter);
      if (old != null) return old;
      rethrow;
    }
  }

  /// Remove earlier revisions once the current text and every picture are
  /// saved, verified and readable. Until then they may be the only copy.
  Future<void> _retire(LibraryChapter chapter) async {
    if (chapter.retired.isEmpty) return;
    for (final file in chapter.reading) {
      if (await local(file) == null) return;
    }
    await _remove(chapter.retired);
  }

  Future<LibraryDocument?> _earlier(
    LibraryEdition edition,
    LibraryChapter chapter,
  ) async {
    for (final copy in chapter.previous) {
      final bytes = await local(copy.file);
      if (bytes == null) continue;
      try {
        return LibraryDocument.parse(bytes, edition, chapter, copy);
      } on FormatException {
        continue;
      }
    }
    return null;
  }

  Future<Uint8List> media(LibraryFile file) => _fetch(file);

  /// A verified local file for the audio player.
  Future<File> audio(LibraryAudio audio) async {
    await _fetch(audio.file);
    return store.file(_item(audio.file));
  }

  Future<void> _remove(Iterable<LibraryFile> files) async {
    for (final file in files) {
      try {
        _verified.remove(file.path);
        final target = store.file(_item(file));
        if (await target.exists()) await target.delete();
      } on FileSystemException {
        // An old copy left behind is replaced or removed later.
        continue;
      }
    }
  }

  // --- Transfers ---------------------------------------------------------

  String? _active;
  final _states = <String, TransferState>{};
  int _doneBytes = 0, _allBytes = 0;

  /// The pack being saved. Only one runs at a time, and leaving the screen
  /// does not stop it.
  String? get active => _active;
  double get progress => _allBytes == 0 ? 0 : _doneBytes / _allBytes;
  TransferState state(LibraryPack pack) =>
      _states[pack.id] ?? TransferState.idle;

  void pause(LibraryPack pack) {
    if (_active != pack.id) return;
    _states[pack.id] = TransferState.pausing;
    notifyListeners();
  }

  /// Save the missing files. Files finished before a pause or a lost
  /// connection are kept, so this also resumes.
  Future<void> save(LibraryPack pack) async {
    if (_active != null || pack.files.isEmpty) return;
    _active = pack.id;
    _states[pack.id] = TransferState.running;
    _doneBytes = 0;
    _allBytes = pack.bytes;
    notifyListeners();
    try {
      await store.transfer(
        [for (final f in pack.files) _item(f)],
        remove: false,
        stopped: () => _states[pack.id] == TransferState.pausing,
        progress: (bytes) {
          _doneBytes = bytes;
          notifyListeners();
        },
      );
      final complete = await savedBytes(pack) == pack.bytes;
      if (complete) {
        for (final chapter in pack.chapters) {
          if (chapter.retired.isEmpty) continue;
          // Opening it proves that the new revision can be read.
          await this.chapter(
            _editions[chapter.file.path]!,
            chapter,
            savedOnly: true,
          );
        }
      }
      _states[pack.id] = complete ? TransferState.done : TransferState.paused;
    } catch (_) {
      _states[pack.id] = TransferState.failed;
    } finally {
      _active = null;
      _changed();
    }
  }

  /// Remove files only. Places, bookmarks, highlights and notes stay.
  Future<void> remove(LibraryPack pack) async {
    if (_active != null) return;
    final files = {
      for (final f in pack.files) f.path: f,
      for (final c in pack.chapters)
        for (final f in c.retired) f.path: f,
    };
    _verified.removeAll(files.keys);
    try {
      await store.transfer(
        [for (final f in files.values) _item(f)],
        remove: true,
        stopped: () => false,
        progress: (_) {},
      );
      _states.remove(pack.id);
    } finally {
      _changed();
    }
  }
}
