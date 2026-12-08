/// Where a job is on the floor, worked out from its scans.
///
/// Nothing here is stored. Every screen asks [progressOf] again with the
/// current time, so the board and the job page can never disagree with the
/// scan log.
library;

import 'model.dart';

/// Where one operation of a job stands.
enum OpStatus {
  /// Not reached yet, or reached and waiting for someone to start it.
  pending,

  /// Started and not yet finished.
  running,

  /// Finished.
  done,

  /// Taken off this job's route by the owner.
  skipped;

  bool get isClosed => this == done || this == skipped;
}

/// Where the job as a whole stands.
enum JobState {
  /// Released to the floor; the first operation has not started.
  queued,

  /// Some operation is being worked on right now.
  running,

  /// Between operations: the last one finished, the next has not started.
  /// This is where parts stall unnoticed.
  waiting,

  /// Every operation is done or skipped.
  finished,
}

class OpProgress {
  const OpProgress({
    required this.seq,
    required this.name,
    required this.status,
    this.startedAt,
    this.endedAt,
    this.startedBy = '',
    this.endedBy = '',
  });

  final int seq;
  final String name;
  final OpStatus status;
  final DateTime? startedAt;

  /// When it finished, or when it was skipped.
  final DateTime? endedAt;
  final String startedBy;
  final String endedBy;

  /// Time on the machine: start to finish, or start to [now] while running.
  Duration worked(DateTime now) {
    final s = startedAt;
    if (s == null || status == OpStatus.skipped) return Duration.zero;
    return _nonNegative((endedAt ?? now).difference(s));
  }
}

class JobProgress {
  const JobProgress({
    required this.job,
    required this.ops,
    required this.state,
    required this.lastMovedAt,
  });

  final Job job;
  final List<OpProgress> ops;
  final JobState state;

  /// The last time the job changed state: its creation, or its latest scan.
  final DateTime lastMovedAt;

  /// The operation being worked on, if any.
  OpProgress? get running {
    for (final o in ops) {
      if (o.status == OpStatus.running) return o;
    }
    return null;
  }

  /// The first operation not yet closed: the one running, or the one the
  /// part is waiting for. Null when the job is finished.
  OpProgress? get current {
    for (final o in ops) {
      if (!o.status.isClosed) return o;
    }
    return null;
  }

  /// The last operation that finished, if any.
  OpProgress? get lastDone {
    OpProgress? last;
    for (final o in ops) {
      if (o.status == OpStatus.done) last = o;
    }
    return last;
  }

  int get closedCount => ops.where((o) => o.status.isClosed).length;

  /// When the last operation closed; null unless finished.
  DateTime? get finishedAt => state == JobState.finished ? lastMovedAt : null;

  /// How long the part has been sitting with nobody working on it. Zero
  /// while an operation is running and once the job is finished.
  Duration idle(DateTime now) {
    if (state == JobState.running || state == JobState.finished) {
      return Duration.zero;
    }
    return _nonNegative(now.difference(lastMovedAt));
  }

  /// Creation to finish, or creation to [now] if still open.
  Duration leadTime(DateTime now) =>
      _nonNegative((finishedAt ?? now).difference(job.createdAt));

  /// Total time some operation was being worked on.
  Duration workTime(DateTime now) =>
      ops.fold(Duration.zero, (sum, o) => sum + o.worked(now));

  /// Everything in the lead time that was not work: queueing before the
  /// first operation and waiting between operations.
  Duration waitTime(DateTime now) =>
      _nonNegative(leadTime(now) - workTime(now));
}

/// Replays a job's scans, oldest first, into the state of each operation.
///
/// Scans are checked by `decideScan` before they are written, so a valid log
/// never needs correcting here. A log edited by hand is still read safely:
/// a finish with no start, a second start, or anything after an operation
/// closed is ignored.
JobProgress progressOf(Job job, Iterable<ScanEvent> scans) {
  final events = scans.where((e) => e.jobId == job.id).toList()
    ..sort((a, b) => a.at.compareTo(b.at));

  final status = List<OpStatus>.filled(job.route.length, OpStatus.pending);
  final started = List<ScanEvent?>.filled(job.route.length, null);
  final ended = List<ScanEvent?>.filled(job.route.length, null);
  var lastMoved = job.createdAt;

  for (final e in events) {
    final i = e.seq - 1;
    if (i < 0 || i >= job.route.length) continue;
    switch (e.kind) {
      case ScanKind.start when status[i] == OpStatus.pending:
        status[i] = OpStatus.running;
        started[i] = e;
      case ScanKind.end when status[i] == OpStatus.running:
        status[i] = OpStatus.done;
        ended[i] = e;
      case ScanKind.skip when status[i] == OpStatus.pending:
        status[i] = OpStatus.skipped;
        ended[i] = e;
      default:
        continue;
    }
    if (e.at.isAfter(lastMoved)) lastMoved = e.at;
  }

  final ops = [
    for (var i = 0; i < job.route.length; i++)
      OpProgress(
        seq: i + 1,
        name: job.route[i],
        status: status[i],
        startedAt: started[i]?.at,
        endedAt: ended[i]?.at,
        startedBy: started[i]?.operator ?? '',
        endedBy: ended[i]?.operator ?? '',
      ),
  ];

  final JobState state;
  if (status.every((s) => s.isClosed)) {
    state = JobState.finished;
  } else if (status.contains(OpStatus.running)) {
    state = JobState.running;
  } else if (status.any((s) => s.isClosed)) {
    state = JobState.waiting;
  } else {
    state = JobState.queued;
  }

  return JobProgress(job: job, ops: ops, state: state, lastMovedAt: lastMoved);
}

Duration _nonNegative(Duration d) => d.isNegative ? Duration.zero : d;
