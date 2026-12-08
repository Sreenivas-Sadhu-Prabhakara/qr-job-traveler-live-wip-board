/// Manual export: the scan log and a per-job summary as CSV.
///
/// The app keeps everything on the phone, so this is both the backup and the
/// way the numbers reach a spreadsheet. Producing the text is pure; handing
/// it to the share sheet is the UI's job.
library;

import 'format.dart';
import 'model.dart';
import 'progress.dart';

/// Quotes a CSV field when it contains a comma, a quote or a line break
/// (RFC 4180), and neutralises a leading `= + - @` so a spreadsheet does not
/// run a typed-in customer name as a formula.
String csvEscape(String field) {
  var f = field;
  if (f.isNotEmpty && '=+-@\t\r'.contains(f[0])) f = "'$f";
  final quote =
      f.contains(',') ||
      f.contains('"') ||
      f.contains('\n') ||
      f.contains('\r');
  return quote ? '"${f.replaceAll('"', '""')}"' : f;
}

String _row(List<Object> cells) =>
    cells.map((c) => c is String ? csvEscape(c) : '$c').join(',');

/// Every scan, oldest first.
String exportScanLog(Workshop shop) {
  final lines = ['time,job,part,customer,op_no,operation,event,operator'];
  final events = shop.events.toList()..sort((a, b) => a.at.compareTo(b.at));
  for (final e in events) {
    final job = shop.jobById(e.jobId);
    if (job == null || e.seq > job.route.length) continue;
    lines.add(
      _row([
        formatIsoDateTime(e.at),
        job.number,
        job.part,
        job.customer,
        e.seq,
        job.route[e.seq - 1],
        e.kind.code,
        e.operator,
      ]),
    );
  }
  return '${lines.join('\n')}\n';
}

/// One row per job: where it stands and where its time went, in minutes.
String exportJobSummary(Workshop shop, DateTime now) {
  final lines = [
    'job,part,customer,qty,state,current_op,ops_closed,ops_total,created,'
        'finished,lead_min,work_min,wait_min,idle_now_min',
  ];
  final jobs = shop.jobs.toList()
    ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  for (final job in jobs) {
    final p = progressOf(job, shop.events);
    lines.add(
      _row([
        job.number,
        job.part,
        job.customer,
        job.quantity,
        p.state.name,
        p.current?.name ?? '',
        p.closedCount,
        job.route.length,
        formatIsoDateTime(job.createdAt),
        p.finishedAt == null ? '' : formatIsoDateTime(p.finishedAt!),
        wholeMinutes(p.leadTime(now)),
        wholeMinutes(p.workTime(now)),
        wholeMinutes(p.waitTime(now)),
        wholeMinutes(p.idle(now)),
      ]),
    );
  }
  return '${lines.join('\n')}\n';
}
