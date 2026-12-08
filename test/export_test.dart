import 'package:flutter_test/flutter_test.dart';
import 'package:wip_board/domain/export.dart';
import 'package:wip_board/domain/model.dart';

import 'fixtures.dart';

void main() {
  test('csv fields are quoted and formulas neutralised', () {
    expect(csvEscape('plain'), 'plain');
    expect(csvEscape('a,b'), '"a,b"');
    expect(csvEscape('say "hi"'), '"say ""hi"""');
    expect(csvEscape('=HYPERLINK("x")'), '"\'=HYPERLINK(""x"")"');
    expect(csvEscape('+91 98'), "'+91 98");
    expect(csvEscape('@x'), "'@x");
  });

  final shop = Workshop(
    jobs: [
      Job(
        id: 'j1',
        number: 'J-1',
        part: 'Bush, bronze',
        customer: 'Lim & Sons',
        quantity: 3,
        route: const ['Cutting', 'QC'],
        createdAt: t0,
      ),
    ],
    events: [
      ev(1, ScanKind.end, 30, operator: 'RK'),
      ev(1, ScanKind.start, 10, operator: 'RK'),
    ],
  );

  test('scan log is one row per scan, oldest first', () {
    final lines = exportScanLog(shop).trim().split('\n');
    expect(lines, [
      'time,job,part,customer,op_no,operation,event,operator',
      '2026-12-08 09:10:00,J-1,"Bush, bronze",Lim & Sons,1,Cutting,start,RK',
      '2026-12-08 09:30:00,J-1,"Bush, bronze",Lim & Sons,1,Cutting,end,RK',
    ]);
  });

  test('job summary gives lead, work and wait in minutes', () {
    final lines = exportJobSummary(shop, at(90)).trim().split('\n');
    expect(lines, hasLength(2));
    expect(
      lines[1],
      'J-1,"Bush, bronze",Lim & Sons,3,waiting,QC,1,2,'
      '2026-12-08 09:00:00,,90,20,70,60',
    );
  });

  test('an empty shop exports headers only', () {
    expect(exportScanLog(Workshop.empty).trim().split('\n'), hasLength(1));
    expect(
      exportJobSummary(Workshop.empty, t0).trim().split('\n'),
      hasLength(1),
    );
  });
}
