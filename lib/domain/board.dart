/// The live WIP board: every open job, where it is, and how long it has sat.
library;

import 'model.dart';
import 'progress.dart';

/// One line on the board.
class BoardRow {
  const BoardRow(this.progress, {required this.idle, required this.stalled});

  final JobProgress progress;

  /// Time since the part last moved; zero while it is being worked on.
  final Duration idle;

  /// Idle for longer than the shop's stall threshold.
  final bool stalled;
}

/// How much work is at, or waiting for, one operation across the floor.
class StationLoad {
  const StationLoad(this.name, {this.running = 0, this.waiting = 0});

  final String name;

  /// Jobs being worked on at this operation now.
  final int running;

  /// Jobs whose next operation is this one, not yet started.
  final int waiting;

  StationLoad add({int running = 0, int waiting = 0}) => StationLoad(
    name,
    running: this.running + running,
    waiting: this.waiting + waiting,
  );
}

class Board {
  const Board({
    required this.rows,
    required this.stations,
    required this.finished,
  });

  /// Open jobs, most urgent first: stalled parts, longest idle first, then
  /// other idle parts, then running jobs by how long they have run.
  final List<BoardRow> rows;

  /// Load per operation name, in the order operations first appear in the
  /// shop's routes.
  final List<StationLoad> stations;

  /// Finished jobs, most recently finished first.
  final List<JobProgress> finished;

  int get open => rows.length;
  int get running =>
      rows.where((r) => r.progress.state == JobState.running).length;
  int get idle =>
      rows.where((r) => r.progress.state != JobState.running).length;
  int get stalled => rows.where((r) => r.stalled).length;

  /// Finished on the same calendar day as [now].
  int finishedOn(DateTime now) => finished.where((p) {
    final f = p.finishedAt!;
    return f.year == now.year && f.month == now.month && f.day == now.day;
  }).length;
}

/// Builds the board for [now].
Board buildBoard(Workshop shop, DateTime now) {
  final stall = Duration(minutes: shop.stallMinutes);
  final byJob = <String, List<ScanEvent>>{};
  for (final e in shop.events) {
    (byJob[e.jobId] ??= []).add(e);
  }

  final rows = <BoardRow>[];
  final finished = <JobProgress>[];
  // Keyed case-insensitively so "QC" and "qc" on two travelers are one queue.
  final stations = <String, StationLoad>{};

  for (final job in shop.jobs) {
    final p = progressOf(job, byJob[job.id] ?? const []);
    for (final name in job.route) {
      stations.putIfAbsent(_key(name), () => StationLoad(name.trim()));
    }
    if (p.state == JobState.finished) {
      finished.add(p);
      continue;
    }
    final idle = p.idle(now);
    rows.add(BoardRow(p, idle: idle, stalled: idle > stall));
    final cur = p.current!;
    final k = _key(cur.name);
    stations[k] = cur.status == OpStatus.running
        ? stations[k]!.add(running: 1)
        : stations[k]!.add(waiting: 1);
  }

  rows.sort((a, b) {
    final aRun = a.progress.state == JobState.running;
    final bRun = b.progress.state == JobState.running;
    if (aRun != bRun) return aRun ? 1 : -1;
    if (!aRun) return b.idle.compareTo(a.idle);
    final aw = a.progress.running!.worked(now);
    final bw = b.progress.running!.worked(now);
    return bw.compareTo(aw);
  });
  finished.sort((a, b) => b.finishedAt!.compareTo(a.finishedAt!));

  return Board(
    rows: rows,
    stations: stations.values.toList(),
    finished: finished,
  );
}

String _key(String name) => name.trim().toLowerCase();
