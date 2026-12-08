import 'package:flutter_test/flutter_test.dart';
import 'package:wip_board/data/workshop_repository.dart';
import 'package:wip_board/data/workshop_store.dart';
import 'package:wip_board/domain/board.dart';
import 'package:wip_board/domain/format.dart';
import 'package:wip_board/domain/job_draft.dart';
import 'package:wip_board/domain/model.dart';
import 'package:wip_board/domain/payload.dart';
import 'package:wip_board/domain/progress.dart';

import 'fixtures.dart';

void main() {
  late DateTime clock;
  late WorkshopStore store;
  late Job j;

  setUp(() async {
    clock = t0;
    store = WorkshopStore(WorkshopRepository.unavailable(), clock: () => clock);
    j = (await store.createJob(
      const JobDraft(number: 'J-7', part: 'Pin', route: 'Cutting, QC'),
    ))!;
  });

  test('a job travels its whole route by scans alone', () async {
    store.operator = ' RK ';
    var r = await store.scan(operationPayload('J-7', 1));
    expect(r.ok, isTrue);
    expect(r.message, 'Started Cutting on J-7');
    expect(r.event!.operator, 'RK');

    clock = at(30);
    r = await store.scan('j-7'); // typed by hand: the next step
    expect(r.message, 'Finished Cutting on J-7');

    clock = at(50);
    expect((await store.scan(jobPayload('J-7'))).message, 'Started QC on J-7');
    clock = at(60);
    r = await store.scan(operationPayload('J-7', 2));
    expect(r.message, 'Finished QC on J-7 — job complete');
    expect(store.progressFor(j).state, JobState.finished);

    expect((await store.scan('J-7')).ok, isFalse);
    expect(store.shop.events, hasLength(4));
  });

  test('refused scans write nothing', () async {
    for (final raw in ['https://x.y', 'J-404', operationPayload('J-7', 2)]) {
      final r = await store.scan(raw);
      expect(r.ok, isFalse, reason: raw);
      expect(r.event, isNull);
    }
    expect(store.shop.events, isEmpty);
    expect((await store.scan('J-404')).message, 'No job J-404 on this phone.');
  });

  test('only the latest scan of a job can be undone', () async {
    final first = (await store.scan('J-7')).event!;
    clock = at(30);
    final second = (await store.scan('J-7')).event!;
    expect(await store.undo(first), isFalse);
    expect(await store.undo(second), isTrue);
    expect(store.progressFor(j).state, JobState.running);
    expect(await store.undo(first), isTrue);
    expect(store.progressFor(j).state, JobState.queued);
  });

  test('skip closes the next operation', () async {
    final r = await store.skip(j, 1);
    expect(r.message, 'Skipped Cutting on J-7');
    expect(store.progressFor(j).current!.name, 'QC');
    expect((await store.skip(j, 1)).ok, isFalse);
  });

  test('without storage the store says so after a change', () async {
    expect(store.isPersistent, isFalse);
    expect(store.saveError, isNotNull);
  });

  test('duplicate job numbers are refused', () async {
    final again = await store.createJob(
      const JobDraft(number: 'j-7', part: 'Pin', route: 'QC'),
    );
    expect(again, isNull);
    expect(store.shop.jobs, hasLength(1));
  });

  test('the worked example on the explainer page', () async {
    final s = WorkshopStore(
      WorkshopRepository.unavailable(),
      clock: () => clock,
    );
    DateTime hm(int h, int m) => DateTime(2026, 12, 8, h, m);
    clock = hm(9, 0);
    final job = (await s.createJob(
      const JobDraft(
        number: 'J-1042',
        part: 'Flange',
        quantity: '20',
        route: 'Cutting\nTurning\nMilling\nQC\nDispatch',
      ),
    ))!;
    Future<String> scanAt(int h, int m, String raw) async {
      clock = hm(h, m);
      return (await s.scan(raw)).message;
    }

    expect(await scanAt(9, 10, 'WIP1|J-1042|1'), 'Started Cutting on J-1042');
    expect(await scanAt(9, 40, 'WIP1|J-1042|1'), 'Finished Cutting on J-1042');

    clock = hm(11, 0);
    expect(
      (await s.scan('WIP1|J-1042|3')).message,
      'J-1042 is waiting for Turning (operation 2), not Milling. '
      'Operations go in route order.',
    );

    final row = buildBoard(s.shop, hm(11, 30)).rows.single;
    expect(row.stalled, isTrue);
    expect(formatDuration(row.idle), '1h 50m');

    expect(await scanAt(11, 40, 'WIP1|J-1042|2'), 'Started Turning on J-1042');
    expect(await scanAt(13, 10, 'WIP1|J-1042'), 'Finished Turning on J-1042');
    expect(await scanAt(13, 30, 'WIP1|J-1042'), 'Started Milling on J-1042');
    await scanAt(14, 30, 'WIP1|J-1042');
    await scanAt(14, 40, 'WIP1|J-1042');
    await scanAt(14, 55, 'WIP1|J-1042');
    await scanAt(15, 30, 'WIP1|J-1042');
    expect(
      await scanAt(15, 35, 'WIP1|J-1042|5'),
      'Finished Dispatch on J-1042 — job complete',
    );

    final p = s.progressFor(job);
    final now = hm(18, 0);
    expect(formatDuration(p.leadTime(now)), '6h 35m');
    expect(formatDuration(p.workTime(now)), '3h 20m');
    expect(formatDuration(p.waitTime(now)), '3h 15m');
  });
}
