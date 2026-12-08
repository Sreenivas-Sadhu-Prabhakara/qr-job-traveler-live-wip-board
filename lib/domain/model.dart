/// The shop's jobs and the scan log, and how they are stored.
///
/// The scan log is the source of truth: a job's position on the floor is never
/// stored, it is worked out again from the scans every time (see
/// `progress.dart`). A wrong scan is fixed by removing it, not by editing a
/// status field, so the history always explains the board.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

/// What an operator's scan (or the owner's tap) said about one operation.
enum ScanKind {
  /// Work on the operation began.
  start('start'),

  /// Work on the operation finished; the part is free to move on.
  end('end'),

  /// The owner decided this operation is not needed for this job.
  skip('skip');

  const ScanKind(this.code);

  /// Stable code used in storage and exports.
  final String code;

  static ScanKind? fromCode(String? code) {
    for (final k in ScanKind.values) {
      if (k.code == code) return k;
    }
    return null;
  }
}

/// One job travelling across the floor, as printed on its route card.
class Job {
  const Job({
    required this.id,
    required this.number,
    required this.part,
    required this.route,
    required this.createdAt,
    this.customer = '',
    this.quantity = 1,
    this.note = '',
  });

  /// Internal id; never printed.
  final String id;

  /// The job number printed on the traveler and inside its QR codes.
  /// Normalised (see `normaliseJobNumber`) and unique in the shop.
  final String number;

  final String part;
  final String customer;
  final int quantity;

  /// Operation names in the order the part visits them. Operation *n* on the
  /// traveler (1-based) is `route[n - 1]`.
  final List<String> route;

  final DateTime createdAt;
  final String note;

  Map<String, Object?> toJson() => {
    'id': id,
    'number': number,
    'part': part,
    'customer': customer,
    'quantity': quantity,
    'route': route,
    'createdAt': createdAt.toIso8601String(),
    'note': note,
  };

  static Job? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final number = json['number'];
    final part = json['part'];
    final route = json['route'];
    final created = DateTime.tryParse('${json['createdAt']}');
    if (id is! String || number is! String || part is! String) return null;
    if (route is! List || created == null) return null;
    final steps = route.whereType<String>().toList();
    if (steps.isEmpty) return null;
    final qty = json['quantity'];
    return Job(
      id: id,
      number: number,
      part: part,
      customer: json['customer'] is String ? json['customer'] as String : '',
      quantity: qty is int && qty > 0 ? qty : 1,
      route: List.unmodifiable(steps),
      createdAt: created,
      note: json['note'] is String ? json['note'] as String : '',
    );
  }
}

/// One line in the scan log.
class ScanEvent {
  const ScanEvent({
    required this.id,
    required this.jobId,
    required this.seq,
    required this.kind,
    required this.at,
    this.operator = '',
  });

  final String id;
  final String jobId;

  /// 1-based operation number on the job's route.
  final int seq;
  final ScanKind kind;
  final DateTime at;

  /// Initials or name of whoever scanned; optional.
  final String operator;

  Map<String, Object?> toJson() => {
    'id': id,
    'jobId': jobId,
    'seq': seq,
    'kind': kind.code,
    'at': at.toIso8601String(),
    'operator': operator,
  };

  static ScanEvent? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final jobId = json['jobId'];
    final seq = json['seq'];
    final kind = ScanKind.fromCode(json['kind'] as String?);
    final at = DateTime.tryParse('${json['at']}');
    if (id is! String || jobId is! String || seq is! int || seq < 1) {
      return null;
    }
    if (kind == null || at == null) return null;
    return ScanEvent(
      id: id,
      jobId: jobId,
      seq: seq,
      kind: kind,
      at: at,
      operator: json['operator'] is String ? json['operator'] as String : '',
    );
  }
}

/// The shop's whole state: settings, jobs and the scan log.
class Workshop {
  const Workshop({
    this.shopName = '',
    this.stallMinutes = defaultStallMinutes,
    this.defaultRoute = standardRoute,
    this.jobs = const [],
    this.events = const [],
  });

  /// How long a part may sit between operations before the board flags it.
  static const int defaultStallMinutes = 60;

  /// The route a new job starts from; the owner edits it per job.
  static const List<String> standardRoute = [
    'Cutting',
    'Turning',
    'Milling',
    'QC',
    'Dispatch',
  ];

  static const Workshop empty = Workshop();

  final String shopName;
  final int stallMinutes;
  final List<String> defaultRoute;
  final List<Job> jobs;
  final List<ScanEvent> events;

  Job? jobById(String id) {
    for (final j in jobs) {
      if (j.id == id) return j;
    }
    return null;
  }

  /// Finds a job by its printed number, ignoring case and spacing.
  Job? jobByNumber(String number) {
    final wanted = normaliseJobNumber(number);
    for (final j in jobs) {
      if (j.number == wanted) return j;
    }
    return null;
  }

  /// This job's scans, oldest first.
  List<ScanEvent> eventsFor(String jobId) =>
      events.where((e) => e.jobId == jobId).toList()
        ..sort((a, b) => a.at.compareTo(b.at));

  Workshop copyWith({
    String? shopName,
    int? stallMinutes,
    List<String>? defaultRoute,
    List<Job>? jobs,
    List<ScanEvent>? events,
  }) => Workshop(
    shopName: shopName ?? this.shopName,
    stallMinutes: stallMinutes ?? this.stallMinutes,
    defaultRoute: defaultRoute ?? this.defaultRoute,
    jobs: jobs ?? this.jobs,
    events: events ?? this.events,
  );

  Workshop withJob(Job job) =>
      copyWith(jobs: [...jobs.where((j) => j.id != job.id), job]);

  Workshop withEvent(ScanEvent event) => copyWith(events: [...events, event]);

  Workshop withoutEvent(String eventId) =>
      copyWith(events: events.where((e) => e.id != eventId).toList());

  /// Removes a job and every scan that belongs to it.
  Workshop withoutJob(String jobId) => copyWith(
    jobs: jobs.where((j) => j.id != jobId).toList(),
    events: events.where((e) => e.jobId != jobId).toList(),
  );

  Map<String, Object?> toJson() => {
    'version': 1,
    'shopName': shopName,
    'stallMinutes': stallMinutes,
    'defaultRoute': defaultRoute,
    'jobs': [for (final j in jobs) j.toJson()],
    'events': [for (final e in events) e.toJson()],
  };

  /// Reads a stored workshop. Unreadable records are dropped one by one
  /// rather than losing the whole log; a document that is not a map at all
  /// is a [FormatException].
  static Workshop fromJson(Object? json) {
    if (json is! Map) throw const FormatException('not a workshop document');
    final jobs = <Job>[
      for (final j in (json['jobs'] as List?) ?? const []) ?Job.fromJson(j),
    ];
    final ids = {for (final j in jobs) j.id};
    final events = <ScanEvent>[
      for (final e in (json['events'] as List?) ?? const [])
        ?ScanEvent.fromJson(e),
    ].where((e) => ids.contains(e.jobId)).toList();
    final stall = json['stallMinutes'];
    final route = (json['defaultRoute'] as List?)?.whereType<String>().toList();
    return Workshop(
      shopName: json['shopName'] is String ? json['shopName'] as String : '',
      stallMinutes: stall is int && stall > 0 ? stall : defaultStallMinutes,
      defaultRoute: route == null || route.isEmpty ? standardRoute : route,
      jobs: jobs,
      events: events,
    );
  }
}

/// Upper-cases a job number and collapses inner whitespace, so `j-1042` typed
/// by hand and `J-1042` printed on the card are the same job.
String normaliseJobNumber(String raw) =>
    raw.trim().toUpperCase().replaceAll(RegExp(r'\s+'), ' ');

/// Characters a job number may use: it is printed, typed on a phone, and sits
/// inside a QR payload whose separator is `|`.
final RegExp jobNumberPattern = RegExp(r'^[A-Z0-9][A-Z0-9 ._/\-]{0,23}$');
