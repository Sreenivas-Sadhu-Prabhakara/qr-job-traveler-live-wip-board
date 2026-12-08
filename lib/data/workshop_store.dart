import 'package:flutter/foundation.dart';

import '../domain/job_draft.dart';
import '../domain/model.dart';
import '../domain/payload.dart';
import '../domain/progress.dart';
import '../domain/scan_rules.dart';
import 'workshop_repository.dart';

/// The result of handing one scan to the store.
class ScanResult {
  const ScanResult({required this.ok, required this.message, this.event});

  final bool ok;
  final String message;

  /// The log line written, so the UI can offer to undo it.
  final ScanEvent? event;
}

/// Holds the workshop the app is showing and writes every change straight to
/// the phone. All rules live in `lib/domain/`; this class only decides when
/// to save and where new ids and the current time come from.
class WorkshopStore extends ChangeNotifier {
  WorkshopStore(this._repository, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now,
      _shop = _repository.load();

  final WorkshopRepository _repository;
  final DateTime Function() _clock;

  Workshop _shop;
  Workshop get shop => _shop;

  DateTime now() => _clock();

  String? _saveError;

  /// Set when the last write could not be stored, so the UI can say so
  /// instead of pretending the scan is safe.
  String? get saveError => _saveError;

  bool get isPersistent => _repository.isPersistent;

  /// Who is scanning on this phone; remembered for the session only.
  String operator = '';

  int _sequence = 0;

  String _newId(String prefix) {
    _sequence++;
    final stamp = _clock().microsecondsSinceEpoch.toRadixString(36);
    return '$prefix-$stamp-$_sequence';
  }

  Future<void> _commit(Workshop next) async {
    _shop = next;
    notifyListeners();
    final ok = await _repository.save(next);
    final error = ok ? null : 'This phone would not store the last change.';
    if (error != _saveError) {
      _saveError = error;
      notifyListeners();
    }
  }

  JobProgress progressFor(Job job) => progressOf(job, _shop.events);

  /// Creates a job from the form, or returns null if [JobDraft.problems]
  /// is not empty.
  Future<Job?> createJob(JobDraft draft) async {
    final job = draft.toJob(_shop, id: _newId('j'), now: _clock());
    if (job == null) return null;
    await _commit(_shop.withJob(job));
    return job;
  }

  /// Reads scanned or typed text and, if the rules allow, writes it to the
  /// log. This is the only way a start or finish gets in.
  Future<ScanResult> scan(String text) async {
    final target = parseScan(text);
    if (target == null) {
      return const ScanResult(
        ok: false,
        message: 'Not a traveler code. Scan the QR on the route card.',
      );
    }
    final job = _shop.jobByNumber(target.jobNumber);
    if (job == null) {
      return ScanResult(
        ok: false,
        message: 'No job ${target.jobNumber} on this phone.',
      );
    }
    final at = _clock();
    final decision = decideScan(progressFor(job), seq: target.seq, now: at);
    return _apply(job, decision, at);
  }

  /// The owner takes the next operation off this job's route.
  Future<ScanResult> skip(Job job, int seq) =>
      _apply(job, decideSkip(progressFor(job), seq), _clock());

  Future<ScanResult> _apply(Job job, ScanDecision decision, DateTime at) async {
    switch (decision) {
      case ScanRefused(:final reason):
        return ScanResult(ok: false, message: reason);
      case ScanAccepted(:final kind, :final seq, :final operationName):
        final event = ScanEvent(
          id: _newId('e'),
          jobId: job.id,
          seq: seq,
          kind: kind,
          at: at,
          operator: operator.trim(),
        );
        await _commit(_shop.withEvent(event));
        final verb = switch (kind) {
          ScanKind.start => 'Started',
          ScanKind.end => 'Finished',
          ScanKind.skip => 'Skipped',
        };
        final finished = progressFor(job).state == JobState.finished;
        return ScanResult(
          ok: true,
          message:
              '$verb $operationName on ${job.number}'
              '${finished ? ' — job complete' : ''}',
          event: event,
        );
    }
  }

  /// Removes one scan from the log — the fix for a wrong scan. Only the
  /// job's latest scan can be undone, so the log stays in route order.
  Future<bool> undo(ScanEvent event) async {
    final latest = _shop.eventsFor(event.jobId);
    if (latest.isEmpty || latest.last.id != event.id) return false;
    await _commit(_shop.withoutEvent(event.id));
    return true;
  }

  Future<void> deleteJob(String jobId) => _commit(_shop.withoutJob(jobId));

  Future<void> setShopName(String name) =>
      _commit(_shop.copyWith(shopName: name.trim()));

  Future<void> setStallMinutes(int minutes) async {
    if (minutes < 1 || minutes > 7 * 24 * 60) return;
    await _commit(_shop.copyWith(stallMinutes: minutes));
  }

  Future<void> setDefaultRoute(List<String> route) async {
    if (route.isEmpty || route.length > maxRouteSteps) return;
    await _commit(_shop.copyWith(defaultRoute: route));
  }

  /// Empties the workshop on this phone. There is no copy anywhere else, so
  /// the caller must confirm first.
  Future<void> deleteEverything() async {
    await _repository.clear();
    _shop = Workshop.empty;
    notifyListeners();
  }
}
