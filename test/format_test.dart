import 'package:flutter_test/flutter_test.dart';
import 'package:wip_board/domain/format.dart';

void main() {
  test('durations read at a glance', () {
    expect(formatDuration(const Duration(seconds: 45)), '45s');
    expect(formatDuration(const Duration(minutes: 12, seconds: 59)), '12m');
    expect(formatDuration(const Duration(hours: 2, minutes: 5)), '2h 05m');
    expect(
      formatDuration(const Duration(days: 3, hours: 4, minutes: 9)),
      '3d 4h',
    );
    expect(formatDuration(const Duration(minutes: -5)), '0s');
  });

  test('clock and dates', () {
    final t = DateTime(2026, 1, 5, 7, 3, 9);
    expect(formatClock(t), '07:03');
    expect(formatDayClock(t), '5 Jan 07:03');
    expect(formatIsoDateTime(t), '2026-01-05 07:03:09');
  });
}
