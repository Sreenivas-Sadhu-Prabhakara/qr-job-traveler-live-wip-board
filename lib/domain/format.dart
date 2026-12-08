/// Short, shop-floor ways of writing times and durations.
library;

const List<String> _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String _two(int n) => n.toString().padLeft(2, '0');

/// `45s`, `12m`, `2h 05m`, `3d 4h` — precise enough to act on, short enough
/// to read across a shop floor.
String formatDuration(Duration d) {
  if (d.isNegative) d = Duration.zero;
  if (d.inMinutes < 1) return '${d.inSeconds}s';
  if (d.inHours < 1) return '${d.inMinutes}m';
  if (d.inDays < 1) return '${d.inHours}h ${_two(d.inMinutes % 60)}m';
  return '${d.inDays}d ${d.inHours % 24}h';
}

/// `14:05` — 24-hour clock, the way shop travelers are usually filled in.
String formatClock(DateTime t) => '${_two(t.hour)}:${_two(t.minute)}';

/// `8 Dec 14:05`.
String formatDayClock(DateTime t) =>
    '${t.day} ${_months[t.month - 1]} ${formatClock(t)}';

/// `2026-12-08`.
String formatIsoDate(DateTime t) => '${t.year}-${_two(t.month)}-${_two(t.day)}';

/// `2026-12-08 14:05:09` in local time, which a spreadsheet reads as a date.
String formatIsoDateTime(DateTime t) =>
    '${formatIsoDate(t)} ${formatClock(t)}:${_two(t.second)}';

/// Whole minutes, for exports; a spreadsheet can sum these.
int wholeMinutes(Duration d) => d.isNegative ? 0 : d.inMinutes;
