import 'package:flutter_test/flutter_test.dart';
import 'package:wip_board/domain/model.dart';
import 'package:wip_board/domain/progress.dart';

import 'fixtures.dart';

void main() {
  test('a new job is queued and idle since release', () {
    final p = progressOf(job(), const []);
    expect(p.state, JobState.queued);
    expect(p.current!.name, 'Cutting');
    expect(p.running, isNull);
    expect(p.idle(at(45)), const Duration(minutes: 45));
    expect(p.closedCount, 0);
  });

  test('start makes it running with no idle time', () {
    final p = progressOf(job(), [ev(1, ScanKind.start, 10)]);
    expect(p.state, JobState.running);
    expect(p.running!.name, 'Cutting');
    expect(p.idle(at(90)), Duration.zero);
    expect(p.running!.worked(at(40)), const Duration(minutes: 30));
  });

  test('between operations the part waits, idle since the last finish', () {
    final p = progressOf(job(), [
      ev(1, ScanKind.start, 10),
      ev(1, ScanKind.end, 40),
    ]);
    expect(p.state, JobState.waiting);
    expect(p.current!.name, 'Turning');
    expect(p.lastDone!.name, 'Cutting');
    expect(p.idle(at(100)), const Duration(minutes: 60));
  });

  test('lead time splits exactly into work and wait', () {
    final events = [
      ev(1, ScanKind.start, 10, operator: 'RK'),
      ev(1, ScanKind.end, 40, operator: 'RK'),
      ev(2, ScanKind.start, 100),
      ev(2, ScanKind.end, 160),
      ev(3, ScanKind.skip, 170),
      ev(4, ScanKind.start, 200),
      ev(4, ScanKind.end, 215),
    ];
    // Out of order in the list: replay sorts by time.
    final p = progressOf(job(), events.reversed);
    final now = at(999);
    expect(p.state, JobState.finished);
    expect(p.finishedAt, at(215));
    expect(p.leadTime(now), const Duration(minutes: 215));
    expect(p.workTime(now), const Duration(minutes: 30 + 60 + 15));
    expect(p.waitTime(now), const Duration(minutes: 215 - 105));
    expect(p.idle(now), Duration.zero);
    expect(p.ops[0].startedBy, 'RK');
    expect(p.ops[2].status, OpStatus.skipped);
    expect(p.ops[2].worked(now), Duration.zero);
  });

  test('a hand-edited log is read defensively', () {
    final p = progressOf(job(), [
      ev(2, ScanKind.end, 5), // finish without start: ignored
      ev(1, ScanKind.start, 10),
      ev(1, ScanKind.start, 20), // second start: ignored
      ev(9, ScanKind.start, 30), // no operation 9: ignored
      ev(1, ScanKind.start, 1, jobId: 'other'), // another job: ignored
    ]);
    expect(p.state, JobState.running);
    expect(p.ops[0].startedAt, at(10));
    expect(p.ops[1].status, OpStatus.pending);
    expect(p.lastMovedAt, at(10));
  });

  test('a clock set backwards never yields negative durations', () {
    final p = progressOf(job(createdMin: 60), const []);
    expect(p.idle(at(0)), Duration.zero);
    expect(p.leadTime(at(0)), Duration.zero);
  });
}
