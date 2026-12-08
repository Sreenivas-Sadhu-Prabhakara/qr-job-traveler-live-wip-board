import 'package:flutter_test/flutter_test.dart';
import 'package:wip_board/domain/board.dart';
import 'package:wip_board/domain/model.dart';

import 'fixtures.dart';

void main() {
  final shop = Workshop(
    stallMinutes: 60,
    jobs: [
      job(id: 'a', number: 'A'), // queued since 09:00
      job(id: 'b', number: 'B', route: const ['Cutting', 'qc ']),
      job(id: 'c', number: 'C'),
      job(id: 'd', number: 'D', route: const ['Cutting']),
      job(id: 'e', number: 'E', createdMin: 200), // queued, fresh
    ],
    events: [
      // B: cut 09:10–09:40, waiting for QC since 09:40.
      ev(1, ScanKind.start, 10, jobId: 'b'),
      ev(1, ScanKind.end, 40, jobId: 'b'),
      // C: cutting since 10:00.
      ev(1, ScanKind.start, 60, jobId: 'c'),
      // D: done at 09:30.
      ev(1, ScanKind.start, 20, jobId: 'd'),
      ev(1, ScanKind.end, 30, jobId: 'd'),
    ],
  );
  final now = at(210); // 12:30
  final board = buildBoard(shop, now);

  test('open jobs: idle longest first, running last', () {
    expect(board.rows.map((r) => r.progress.job.number).toList(), [
      'A',
      'B',
      'E',
      'C',
    ]);
    expect(board.rows[0].idle, const Duration(minutes: 210));
    expect(board.rows[1].idle, const Duration(minutes: 170));
    expect(board.rows[3].idle, Duration.zero);
  });

  test('stalled means idle past the threshold, never running', () {
    expect(board.rows.map((r) => r.stalled).toList(), [
      true,
      true,
      false,
      false,
    ]);
    expect(board.stalled, 2);
    expect(board.running, 1);
    expect(board.idle, 3);
    expect(board.open, 4);
  });

  test('exactly at the threshold is not yet stalled', () {
    final b = buildBoard(shop.copyWith(stallMinutes: 210), now);
    expect(b.rows.first.stalled, isFalse);
  });

  test('station load merges names across travelers', () {
    final byName = {for (final s in board.stations) s.name: s};
    expect(byName.keys, ['Cutting', 'Turning', 'Milling', 'QC']);
    expect(byName['Cutting']!.waiting, 2); // A and E
    expect(byName['Cutting']!.running, 1); // C
    expect(byName['QC']!.waiting, 1); // B, whose route says "qc "
    expect(byName['Turning']!.waiting, 0);
  });

  test('finished jobs are listed apart and counted per day', () {
    expect(board.finished.map((p) => p.job.number), ['D']);
    expect(board.finishedOn(now), 1);
    expect(board.finishedOn(now.add(const Duration(days: 1))), 0);
  });

  test('two running jobs: the one running longer comes first', () {
    final s = Workshop(
      jobs: [
        job(id: 'x', number: 'X'),
        job(id: 'y', number: 'Y'),
      ],
      events: [
        ev(1, ScanKind.start, 50, jobId: 'x'),
        ev(1, ScanKind.start, 10, jobId: 'y'),
      ],
    );
    expect(buildBoard(s, at(60)).rows.map((r) => r.progress.job.number), [
      'Y',
      'X',
    ]);
  });

  test('an empty shop has an empty board', () {
    final b = buildBoard(Workshop.empty, now);
    expect(b.rows, isEmpty);
    expect(b.stations, isEmpty);
    expect(b.finished, isEmpty);
  });
}
