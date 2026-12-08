/// What a scan is allowed to do.
///
/// This is the one gate between an operator's scan and the log. A part moves
/// through its route in order, one operation at a time, so the rules are:
///
/// 1. A finished job takes no more scans.
/// 2. The job QR means "the next thing": finish the running operation, or
///    start the next one.
/// 3. An operation QR starts that operation if it is next in line, or
///    finishes it if it is running.
/// 4. Only one operation of a job runs at a time, and none may be started
///    ahead of an earlier one that is still open. The owner can skip an
///    operation that is not needed (see [decideSkip]); operators cannot.
/// 5. A finish arriving within [doubleScanGuard] of the start is refused as a
///    double scan — the camera reading the same card twice — rather than
///    recording a two-second operation.
library;

import 'format.dart';
import 'model.dart';
import 'progress.dart';

/// Shortest believable operation; anything faster is a repeated read.
const Duration doubleScanGuard = Duration(seconds: 20);

/// The verdict on one scan.
sealed class ScanDecision {
  const ScanDecision();
}

/// The scan is good: record [kind] against operation [seq].
class ScanAccepted extends ScanDecision {
  const ScanAccepted(this.kind, this.seq, this.operationName);

  final ScanKind kind;
  final int seq;
  final String operationName;

  @override
  bool operator ==(Object other) =>
      other is ScanAccepted && other.kind == kind && other.seq == seq;

  @override
  int get hashCode => Object.hash(kind, seq);

  @override
  String toString() => 'ScanAccepted(${kind.code} $seq $operationName)';
}

/// The scan is refused, with a sentence the operator can act on.
class ScanRefused extends ScanDecision {
  const ScanRefused(this.reason);

  final String reason;

  @override
  String toString() => 'ScanRefused($reason)';
}

/// Decides what a scan of [job] means. [seq] is the operation named by the
/// QR, or null for the job QR.
ScanDecision decideScan(
  JobProgress progress, {
  int? seq,
  required DateTime now,
}) {
  final job = progress.job;
  if (progress.state == JobState.finished) {
    return ScanRefused(
      '${job.number} is finished — all ${job.route.length} operations are closed.',
    );
  }

  final running = progress.running;
  final next = progress.current!;
  final target = seq == null
      ? (running ?? next)
      : (seq >= 1 && seq <= progress.ops.length ? progress.ops[seq - 1] : null);

  if (target == null) {
    return ScanRefused(
      '${job.number} has no operation $seq; its route has ${job.route.length}.',
    );
  }

  switch (target.status) {
    case OpStatus.running:
      final since = now.difference(target.startedAt!);
      if (since < doubleScanGuard) {
        return ScanRefused(
          '${target.name} on ${job.number} was started ${formatDuration(since)} '
          'ago. Scanned twice? Scan again when the operation is finished.',
        );
      }
      return ScanAccepted(ScanKind.end, target.seq, target.name);
    case OpStatus.done:
      return ScanRefused(
        '${target.name} on ${job.number} is already done '
        '(finished ${formatClock(target.endedAt!)}).',
      );
    case OpStatus.skipped:
      return ScanRefused(
        '${target.name} was taken off the route of ${job.number}.',
      );
    case OpStatus.pending:
      if (running != null) {
        return ScanRefused(
          '${running.name} is still running on ${job.number}. '
          'Finish it before starting ${target.name}.',
        );
      }
      if (target.seq != next.seq) {
        return ScanRefused(
          '${job.number} is waiting for ${next.name} (operation ${next.seq}), '
          'not ${target.name}. Operations go in route order.',
        );
      }
      return ScanAccepted(ScanKind.start, target.seq, target.name);
  }
}

/// The owner removes the next pending operation from this job's route.
/// Only the operation the part is waiting for can be skipped, and only while
/// nothing is running, so the log stays in route order.
ScanDecision decideSkip(JobProgress progress, int seq) {
  final next = progress.current;
  if (next == null) {
    return ScanRefused('${progress.job.number} is already finished.');
  }
  if (progress.running != null) {
    return ScanRefused(
      'Finish ${progress.running!.name} before skipping anything.',
    );
  }
  if (seq != next.seq) {
    return ScanRefused(
      'Only the next operation, ${next.name}, can be skipped.',
    );
  }
  return ScanAccepted(ScanKind.skip, seq, next.name);
}
