/// What is inside each QR code on a traveler, and how a scan is read back.
///
/// A traveler carries one QR for the job and one per operation:
///
///   `WIP1|J-1042`     the job: "do the next thing on this job"
///   `WIP1|J-1042|3`   operation 3 of the job: "start or finish this one"
///
/// `WIP1` marks the format and its version, so a QR from some other system
/// scanned by mistake is refused instead of being taken for a job number.
/// The same text can come from the phone camera, a USB or Bluetooth scanner
/// that types like a keyboard, or a person typing the job number by hand.
library;

import 'model.dart';

const String payloadPrefix = 'WIP1';

/// The QR text for a whole job.
String jobPayload(String jobNumber) => '$payloadPrefix|$jobNumber';

/// The QR text for one operation (1-based) of a job.
String operationPayload(String jobNumber, int seq) =>
    '$payloadPrefix|$jobNumber|$seq';

/// A scan, read: which job, and which operation if the code named one.
class ScanTarget {
  const ScanTarget(this.jobNumber, [this.seq]);

  final String jobNumber;

  /// Null when the job QR (or a bare job number) was scanned.
  final int? seq;

  @override
  bool operator ==(Object other) =>
      other is ScanTarget && other.jobNumber == jobNumber && other.seq == seq;

  @override
  int get hashCode => Object.hash(jobNumber, seq);

  @override
  String toString() => 'ScanTarget($jobNumber, $seq)';
}

/// Reads scanned or typed text. Returns null for anything that is not one of
/// ours.
///
/// Accepted:
/// * `WIP1|<job>` and `WIP1|<job>|<op>` — from the printed QR codes;
/// * a bare job number, e.g. `j-1042`, typed by hand;
/// * a job number and an operation typed as `J-1042 #3`.
///
/// A bare `J-1042 3` is read as the job number `J-1042 3`, because spaces
/// are allowed in job numbers; the `#` is what marks an operation.
ScanTarget? parseScan(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return null;

  if (text.startsWith('$payloadPrefix|')) {
    final parts = text.split('|');
    if (parts.length < 2 || parts.length > 3) return null;
    final number = normaliseJobNumber(parts[1]);
    if (!jobNumberPattern.hasMatch(number)) return null;
    if (parts.length == 2) return ScanTarget(number);
    final seq = int.tryParse(parts[2].trim());
    if (seq == null || seq < 1 || seq > 99) return null;
    return ScanTarget(number, seq);
  }

  // Any other QR format (a URL, a UPI code, another system's label) is not a
  // traveler, whatever it looks like.
  if (text.contains('|') || text.contains(':')) return null;

  final manual = RegExp(r'^(.+?)\s*#\s*(\d{1,2})$').firstMatch(text);
  if (manual != null) {
    final number = normaliseJobNumber(manual.group(1)!);
    final seq = int.parse(manual.group(2)!);
    if (jobNumberPattern.hasMatch(number) && seq >= 1) {
      return ScanTarget(number, seq);
    }
    return null;
  }

  final number = normaliseJobNumber(text);
  return jobNumberPattern.hasMatch(number) ? ScanTarget(number) : null;
}
