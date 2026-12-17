import 'package:flutter/foundation.dart';
import 'models.dart';
import 'repository.dart';

class StudyController extends ChangeNotifier {
  StudyController(
    this.repository,
    this.ayah,
    this.preferred, {
    this.ownsRepository = true,
    String? initialEdition,
  }) : _preferredEdition = initialEdition;
  final bool ownsRepository;
  final TafsirRepository repository;
  Ayah ayah;
  String preferred;
  List<Edition> catalog = [];
  String work = 'Ibn Kathir';
  List<String> get works => <String>{
    for (final edition in Edition.core) edition.work,
    for (final edition in catalog) edition.work,
  }.toList();
  final available = <Reading>[];
  List<String> get languages =>
      available.map((r) => r.edition.language).toSet().toList();
  Reading? selected;
  bool loading = false, failed = false;
  int _request = 0;
  String? _preferredEdition;
  bool _chosen = false;
  List<Report>? _reports;
  List<Report>? matches;
  bool reportError = false;
  List<Report>? _muslim;
  List<Report> get additional => [
    for (final r in _muslim ?? <Report>[])
      if (muslimIndex[ayah]?.contains(r.number) == true) r,
  ];
  bool muslimError = false;
  Future<void> loadMuslim() async {
    if (!muslimIndex.containsKey(ayah) || _muslim != null) return;
    muslimError = false;
    try {
      _muslim = await repository.muslim();
    } on Exception {
      muslimError = true;
    }
    if (!_closed) notifyListeners();
  }

  bool _fetchingReports = false;
  bool _closed = false;

  // Share in-flight reads with the auxiliary sections. Keep completed readings
  // for this ayah only. Storage changes and retry must bypass this cache.
  final _entries = <String, Future<Reading?>>{};
  final _ready = <String, Reading>{};
  void invalidate() {
    _entries.clear();
    _ready.clear();
  }

  Future<Reading?> entry(Edition edition) {
    final key = edition.slug;
    final pending = _entries[key];
    if (pending != null) return pending;
    final requested = ayah;
    late final Future<Reading?> task;
    task = repository
        .read(edition, requested)
        .timeout(const Duration(seconds: 25))
        .then((r) {
          if (r != null && (r.edition.slug != key || !validProse(r.text))) {
            throw const FormatException('Invalid reading');
          }
          if (r != null && _entries[key] == task) _ready[key] = r;
          return r;
        })
        .whenComplete(() {
          if (_entries[key] == task && !_ready.containsKey(key)) {
            _entries.remove(key);
          }
        });
    return _entries[key] = task;
  }

  Future<void> load({String? scholar, Ayah? target}) async {
    if (_closed) return;
    final request = ++_request;
    if (target != null) {
      if (target != ayah) invalidate();
      ayah = target;
      matches = _reports == null ? null : reportsFor(_reports!, ayah);
    }
    work = scholar ?? work;
    if (catalog.isNotEmpty && !works.contains(work)) work = works.first;
    selected = null;
    _chosen = false;
    available.clear();
    failed = false;
    loading = true;
    notifyListeners();
    if (catalog.isEmpty) {
      try {
        final rows = await repository.catalog().timeout(
          const Duration(seconds: 18),
        );
        if (request != _request) return;
        if (rows.isEmpty) throw const FormatException('Empty catalog');
        catalog = rows;
        if (!works.contains(work)) work = works.first;
        notifyListeners();
      } on Exception {
        if (request != _request) return;
        failed = true;
      }
    }
    if (!works.contains(work)) work = works.first;
    final queue = catalog.where((e) => e.work == work).toList();
    // A cached work remains readable after loss of the remote catalog.
    final cachedOnly = queue.isEmpty;
    if (cachedOnly) {
      queue.addAll(Edition.core.where((item) => item.work == work));
    }
    final requestedAyah = ayah;
    int rank(Edition e) => e.slug == _preferredEdition
        ? -1
        : e.language == preferred
        ? 0
        : e.language == 'english'
        ? 1
        : e.language == 'arabic'
        ? 2
        : 3;
    queue.sort((a, b) => rank(a).compareTo(rank(b)));
    for (final edition in queue) {
      if (_ready[edition.slug] case final cached?) available.add(cached);
    }
    selected = available.firstOrNull;
    if (selected != null) notifyListeners();
    final todo = queue
        .where((e) => !_ready.containsKey(e.slug))
        .toList()
        .iterator;
    Future<void> worker() async {
      while (request == _request && todo.moveNext()) {
        final edition = todo.current;
        try {
          // Bound the entire operation, including platform storage and
          // decoding, so one stalled edition cannot hold the selector open.
          final lookup = cachedOnly
              ? repository.savedReading(edition, requestedAyah)
              : entry(edition);
          final reading = await lookup.timeout(
            Duration(seconds: cachedOnly ? 10 : 25),
          );
          if (request != _request) return;
          if (reading == null || !validProse(reading.text)) continue;
          available.add(reading);
          available.sort(
            (a, b) =>
                queue.indexOf(a.edition).compareTo(queue.indexOf(b.edition)),
          );
          if (!_chosen) selected = available.first;
          notifyListeners();
        } on Exception {
          if (request == _request) failed = true;
        }
      }
    }

    await Future.wait(List.generate(4, (_) => worker()));
    if (request != _request) return;
    loading = false;
    if (cachedOnly && selected != null) failed = false;
    notifyListeners();
  }

  void choose(Reading reading) {
    preferred = reading.edition.language;
    _chosen = true;
    _preferredEdition = reading.edition.slug;
    selected = reading;
    notifyListeners();
  }

  Future<void> references() async {
    loadMuslim();
    if (_fetchingReports || matches != null) return;
    reportError = false;
    _fetchingReports = true;
    notifyListeners();
    try {
      _reports = await repository.reports();
      matches = reportsFor(_reports!, ayah);
    } on Exception {
      reportError = true;
    } finally {
      _fetchingReports = false;
      if (!_closed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _closed = true;
    invalidate();
    _request++;
    if (ownsRepository) repository.close();
    super.dispose();
  }
}
