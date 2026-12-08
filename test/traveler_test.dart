import 'package:flutter_test/flutter_test.dart';
import 'package:wip_board/domain/model.dart';
import 'package:wip_board/domain/payload.dart';
import 'package:wip_board/domain/traveler_svg.dart';

import 'fixtures.dart';

void main() {
  test('qr matrix is square, sized by version, with finder patterns', () {
    final m = qrMatrix(operationPayload('J-1042', 3));
    final n = m.length;
    expect((n - 17) % 4, 0, reason: 'QR sizes are 17 + 4 × version');
    for (final row in m) {
      expect(row, hasLength(n));
    }
    // The three 7×7 finder squares have dark corners and a light ring.
    for (final (r, c) in [(0, 0), (0, n - 7), (n - 7, 0)]) {
      expect(m[r][c], isTrue);
      expect(m[r + 6][c + 6], isTrue);
      expect(m[r + 1][c + 1], isFalse);
      expect(m[r + 3][c + 3], isTrue);
    }
  });

  test('different payloads give different codes', () {
    expect(
      qrMatrix(operationPayload('J-1', 1)),
      isNot(qrMatrix(operationPayload('J-1', 2))),
    );
  });

  test('traveler carries one QR for the job and one per operation', () {
    final svg = travelerSvg(job(), shopName: 'Sri Ganesh Engg');
    expect(svg, startsWith('<svg xmlns="http://www.w3.org/2000/svg"'));
    expect(svg, endsWith('</svg>'));
    expect(RegExp('<path d=').allMatches(svg), hasLength(1 + 4));
    expect(svg, contains('J-1042'));
    expect(svg, contains('Sri Ganesh Engg'));
    for (final op in ['Cutting', 'Turning', 'Milling', 'QC']) {
      expect(svg, contains('>$op<'));
    }
  });

  test('every dark module is drawn, in the quiet zone offset', () {
    final j = job(route: const ['QC']);
    final svg = travelerSvg(j);
    final drawn = RegExp(r'M\d+ \d+h1v1h-1z').allMatches(svg).length;
    final dark = [
      for (final p in [jobPayload(j.number), operationPayload(j.number, 1)])
        qrMatrix(p).expand((r) => r).where((d) => d).length,
    ].reduce((a, b) => a + b);
    expect(drawn, dark);
    expect(svg, isNot(contains('M0 ')), reason: 'four-module quiet zone');
  });

  test('typed text cannot break the SVG', () {
    final j = Job(
      id: 'x',
      number: 'J-1',
      part: '<script>alert(1)</script> & "co"',
      route: const ['Weld & grind'],
      createdAt: t0,
    );
    final svg = travelerSvg(j);
    expect(svg, isNot(contains('<script>')));
    expect(svg, contains('&lt;script&gt;'));
    expect(svg, contains('Weld &amp; grind'));
  });

  test('a long route makes the page taller, not the codes smaller', () {
    double height(int ops) {
      final svg = travelerSvg(
        job(route: [for (var i = 0; i < ops; i++) 'Op $i']),
      );
      return double.parse(
        RegExp(r'height="([\d.]+)"').firstMatch(svg)!.group(1)!,
      );
    }

    expect(height(10) - height(5), 5 * 112);
  });
}
