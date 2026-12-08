import 'package:flutter_test/flutter_test.dart';
import 'package:wip_board/domain/payload.dart';

void main() {
  test('payloads round-trip through the parser', () {
    expect(jobPayload('J-1042'), 'WIP1|J-1042');
    expect(operationPayload('J-1042', 3), 'WIP1|J-1042|3');
    expect(parseScan(jobPayload('J-1042')), const ScanTarget('J-1042'));
    expect(
      parseScan(operationPayload('J-1042', 3)),
      const ScanTarget('J-1042', 3),
    );
  });

  test('scanner noise and case are tolerated', () {
    expect(parseScan('  WIP1|j-1042|2\n'), const ScanTarget('J-1042', 2));
    expect(parseScan('j-1042'), const ScanTarget('J-1042'));
    expect(parseScan('po 77/b'), const ScanTarget('PO 77/B'));
  });

  test('a typed operation uses #', () {
    expect(parseScan('j-1042 #3'), const ScanTarget('J-1042', 3));
    expect(parseScan('J-1042#12'), const ScanTarget('J-1042', 12));
    // Without #, the trailing number is part of the job number.
    expect(parseScan('J-1042 3'), const ScanTarget('J-1042 3'));
  });

  const refused = <String>[
    '',
    '   ',
    'https://example.com/J-1042',
    'upi://pay?pa=shop@bank',
    'WIP2|J-1042',
    'WIP1|',
    'WIP1|J-1042|0',
    'WIP1|J-1042|x',
    'WIP1|J-1042|3|9',
    'WIP1|-bad',
    '#3',
    'a-very-long-job-number-over-24-characters',
  ];
  for (final raw in refused) {
    test('refuses "$raw"', () => expect(parseScan(raw), isNull));
  }
}
