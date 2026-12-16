import 'package:flutter/foundation.dart';
import 'models.dart';
import 'repository.dart';

class StudyController extends ChangeNotifier {
  StudyController(
    this.repository,
    this.ayah,
    this.preferred, {
    this.ownsRepository = true,
  });
  final bool ownsRepository;
  final TafsirRepository repository;
  Ayah ayah;
  String preferred;
  List<Edition> catalog = [];
  String work = 'Ibn Kathir';
  List<String> get works => catalog.map((e) => e.work).toSet().toList();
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

  Future<void> load({String? scholar, Ayah? target}) async {
    final request = ++_request;
    if (target != null) {
      ayah = target;
      matches = _reports == null ? null : reportsFor(_reports!, ayah);
    }
    work = scholar ?? work;
    selected = null;
    _chosen = false;
    available.clear();
    failed = false;
    loading = true;
    notifyListeners();
    if (catalog.isEmpty) {
      try {
        final rows = await repository.catalog();
        if (request != _request) return;
        catalog = rows;
        if (!works.contains(work)) work = works.first;
        notifyListeners();
      } on Exception {
        if (request != _request) return;
        failed = true;
      }
    }
    final queue = catalog.where((e) => e.work == work).toList();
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
    final todo = queue.iterator;
    Future<void> worker() async {
      while (request == _request && todo.moveNext()) {
        final edition = todo.current;
        try {
          final reading = await repository.read(edition, ayah);
          if (request != _request) return;
          if (reading == null) continue;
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
    _request++;
    if (ownsRepository) repository.close();
    super.dispose();
  }
}
