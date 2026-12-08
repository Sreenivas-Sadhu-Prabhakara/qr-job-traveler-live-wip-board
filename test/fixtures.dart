import 'package:wip_board/domain/model.dart';

/// 8 Dec 2026, 09:00 local: the start of a shift.
final DateTime t0 = DateTime(2026, 12, 8, 9);

DateTime at(int minutes) => t0.add(Duration(minutes: minutes));

Job job({
  String id = 'j1',
  String number = 'J-1042',
  List<String> route = const ['Cutting', 'Turning', 'Milling', 'QC'],
  int createdMin = 0,
}) => Job(
  id: id,
  number: number,
  part: 'Flange 80',
  customer: 'Acme',
  quantity: 20,
  route: route,
  createdAt: at(createdMin),
);

int _n = 0;

ScanEvent ev(
  int seq,
  ScanKind kind,
  int minute, {
  String jobId = 'j1',
  String operator = '',
}) => ScanEvent(
  id: 'e${_n++}',
  jobId: jobId,
  seq: seq,
  kind: kind,
  at: at(minute),
  operator: operator,
);
