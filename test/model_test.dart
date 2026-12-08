import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:wip_board/domain/model.dart';

import 'fixtures.dart';

void main() {
  test('the workshop survives a JSON round trip', () {
    final shop = Workshop(
      shopName: 'Sri Ganesh Engg',
      stallMinutes: 45,
      defaultRoute: const ['Cut', 'QC'],
      jobs: [job()],
      events: [ev(1, ScanKind.start, 5, operator: 'RK')],
    );
    final back = Workshop.fromJson(jsonDecode(jsonEncode(shop.toJson())));
    expect(back.shopName, 'Sri Ganesh Engg');
    expect(back.stallMinutes, 45);
    expect(back.defaultRoute, ['Cut', 'QC']);
    expect(back.jobs.single.number, 'J-1042');
    expect(back.jobs.single.route, job().route);
    expect(back.jobs.single.createdAt, t0);
    expect(back.events.single.kind, ScanKind.start);
    expect(back.events.single.operator, 'RK');
  });

  test('bad records are dropped one by one, not the whole log', () {
    final back = Workshop.fromJson({
      'stallMinutes': -3,
      'jobs': [
        job().toJson(),
        {'id': 'broken'},
        'nonsense',
      ],
      'events': [
        ev(1, ScanKind.start, 5).toJson(),
        {...ev(1, ScanKind.end, 9).toJson(), 'kind': 'teleport'},
        ev(1, ScanKind.start, 5, jobId: 'deleted-job').toJson(),
      ],
    });
    expect(back.jobs, hasLength(1));
    expect(back.events, hasLength(1));
    expect(back.stallMinutes, Workshop.defaultStallMinutes);
    expect(back.defaultRoute, Workshop.standardRoute);
  });

  test('a document that is not a workshop is a FormatException', () {
    expect(() => Workshop.fromJson([1, 2]), throwsFormatException);
  });

  test('job lookup by number ignores case and spacing', () {
    final shop = Workshop(jobs: [job(number: 'PO 77/B')]);
    expect(shop.jobByNumber('  po   77/b')?.id, 'j1');
    expect(shop.jobByNumber('PO 77'), isNull);
  });

  test('deleting a job deletes its scans', () {
    final shop = Workshop(
      jobs: [
        job(),
        job(id: 'j2', number: 'J-2'),
      ],
      events: [
        ev(1, ScanKind.start, 1),
        ev(1, ScanKind.start, 1, jobId: 'j2'),
      ],
    ).withoutJob('j1');
    expect(shop.jobs.single.id, 'j2');
    expect(shop.events.single.jobId, 'j2');
  });
}
