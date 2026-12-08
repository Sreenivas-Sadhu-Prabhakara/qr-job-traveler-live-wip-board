import 'package:flutter_test/flutter_test.dart';
import 'package:wip_board/domain/model.dart';
import 'package:wip_board/domain/progress.dart';
import 'package:wip_board/domain/scan_rules.dart';

import 'fixtures.dart';

JobProgress p(List<ScanEvent> e) => progressOf(job(), e);

String refusal(ScanDecision d) => (d as ScanRefused).reason;

void main() {
  group('job QR: the next thing', () {
    test('starts the first operation of a new job', () {
      expect(
        decideScan(p([]), now: at(5)),
        const ScanAccepted(ScanKind.start, 1, 'Cutting'),
      );
    });

    test('finishes the running operation', () {
      expect(
        decideScan(p([ev(1, ScanKind.start, 5)]), now: at(30)),
        const ScanAccepted(ScanKind.end, 1, 'Cutting'),
      );
    });

    test('starts the next operation after a finish', () {
      final d = decideScan(
        p([ev(1, ScanKind.start, 5), ev(1, ScanKind.end, 30)]),
        now: at(60),
      );
      expect(d, const ScanAccepted(ScanKind.start, 2, 'Turning'));
    });

    test('starts the operation after a skipped one', () {
      final d = decideScan(p([ev(1, ScanKind.skip, 5)]), now: at(6));
      expect(d, const ScanAccepted(ScanKind.start, 2, 'Turning'));
    });
  });

  group('operation QR', () {
    test('starts the operation that is next', () {
      expect(
        decideScan(p([]), seq: 1, now: at(1)),
        const ScanAccepted(ScanKind.start, 1, 'Cutting'),
      );
    });

    test('finishes the operation that is running', () {
      expect(
        decideScan(p([ev(1, ScanKind.start, 0)]), seq: 1, now: at(10)),
        const ScanAccepted(ScanKind.end, 1, 'Cutting'),
      );
    });

    test('refuses to start out of route order', () {
      final r = refusal(decideScan(p([]), seq: 3, now: at(1)));
      expect(r, contains('waiting for Cutting'));
      expect(r, contains('route order'));
    });

    test('refuses a second operation while one runs', () {
      final events = [
        ev(1, ScanKind.start, 0),
        ev(1, ScanKind.end, 10),
        ev(2, ScanKind.start, 20),
      ];
      final r = refusal(decideScan(p(events), seq: 3, now: at(30)));
      expect(r, contains('Turning is still running'));
    });

    test('refuses an operation that is already done', () {
      final events = [ev(1, ScanKind.start, 0), ev(1, ScanKind.end, 10)];
      final r = refusal(decideScan(p(events), seq: 1, now: at(30)));
      expect(r, contains('already done'));
      expect(r, contains('09:10'));
    });

    test('refuses a skipped operation', () {
      final r = refusal(
        decideScan(p([ev(1, ScanKind.skip, 0)]), seq: 1, now: at(3)),
      );
      expect(r, contains('taken off the route'));
    });

    test('refuses an operation number the route does not have', () {
      expect(
        refusal(decideScan(p([]), seq: 9, now: at(1))),
        contains('no operation 9'),
      );
    });
  });

  test('a finished job takes no more scans', () {
    final all = [
      for (var s = 1; s <= 4; s++) ...[
        ev(s, ScanKind.start, s * 10),
        ev(s, ScanKind.end, s * 10 + 5),
      ],
    ];
    expect(refusal(decideScan(p(all), now: at(99))), contains('finished'));
  });

  test('a double read of the same card is not a finish', () {
    final started = p([ev(1, ScanKind.start, 0)]);
    final tooSoon = t0.add(doubleScanGuard - const Duration(seconds: 1));
    expect(refusal(decideScan(started, now: tooSoon)), contains('twice'));
    expect(
      decideScan(started, now: t0.add(doubleScanGuard)),
      const ScanAccepted(ScanKind.end, 1, 'Cutting'),
    );
  });

  group('skip', () {
    test('only the next operation, and only while nothing runs', () {
      expect(
        decideSkip(p([]), 1),
        const ScanAccepted(ScanKind.skip, 1, 'Cutting'),
      );
      expect(refusal(decideSkip(p([]), 2)), contains('Only the next'));
      expect(
        refusal(decideSkip(p([ev(1, ScanKind.start, 0)]), 2)),
        contains('Finish Cutting'),
      );
    });

    test('nothing to skip on a finished job', () {
      final j = job(route: const ['QC']);
      final done = progressOf(j, [
        ev(1, ScanKind.start, 0),
        ev(1, ScanKind.end, 5),
      ]);
      expect(refusal(decideSkip(done, 1)), contains('already finished'));
    });
  });
}
