import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../data/workshop_store.dart';
import '../domain/format.dart';
import '../domain/payload.dart';
import '../domain/progress.dart';
import '../domain/traveler_svg.dart';
import 'app_scope.dart';
import 'qr_view.dart';
import 'theme.dart';

/// One job: its route, what happened at each operation, and where the time
/// went. Also where the traveler is printed and mistakes are put right.
class JobScreen extends StatelessWidget {
  const JobScreen({required this.jobId, super.key});

  final String jobId;

  void _say(BuildContext context, String text) {
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _report(BuildContext context, Future<ScanResult> f) async {
    final r = await f;
    if (context.mounted) _say(context, r.message);
  }

  Future<void> _shareTraveler(BuildContext context) async {
    final store = WorkshopScope.read(context);
    final job = store.shop.jobById(jobId)!;
    final svg = travelerSvg(job, shopName: store.shop.shopName);
    final name =
        'traveler-${job.number.replaceAll(RegExp(r'[^A-Z0-9._-]'), '_')}.svg';
    try {
      await SharePlus.instance.share(
        ShareParams(
          subject: 'Traveler ${job.number}',
          files: [
            XFile.fromData(
              utf8.encode(svg),
              mimeType: 'image/svg+xml',
              name: name,
            ),
          ],
          fileNameOverrides: [name],
        ),
      );
    } on Exception {
      if (context.mounted) _say(context, 'Could not open the share sheet.');
    }
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final store = WorkshopScope.read(context);
    final job = store.shop.jobById(jobId)!;
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Delete ${job.number}?'),
        content: const Text(
          'The job and all its scans are removed from this phone. '
          'This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (yes != true || !context.mounted) return;
    Navigator.of(context).pop();
    await store.deleteJob(jobId);
  }

  @override
  Widget build(BuildContext context) {
    final store = WorkshopScope.of(context);
    final job = store.shop.jobById(jobId);
    if (job == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('This job is no longer on the phone.')),
      );
    }
    final now = store.now();
    final p = store.progressFor(job);
    final events = store.shop.eventsFor(job.id);
    final scheme = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final next = p.current;

    return Scaffold(
      appBar: AppBar(
        title: Text(job.number),
        actions: [
          IconButton(
            tooltip: 'Delete job',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _confirmDelete(context),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(job.part, style: t.titleLarge),
          Text(
            [
              if (job.customer.isNotEmpty) job.customer,
              'qty ${job.quantity}',
              'released ${formatDayClock(job.createdAt)}',
            ].join(' · '),
          ),
          if (job.note.isNotEmpty) Text(job.note),
          const SizedBox(height: 12),
          Text(
            switch (p.state) {
              JobState.finished => 'Finished ${formatDayClock(p.finishedAt!)}',
              JobState.running =>
                'At ${p.running!.name} for ${formatDuration(p.running!.worked(now))}',
              JobState.queued =>
                'Waiting for ${next!.name} · idle ${formatDuration(p.idle(now))}',
              JobState.waiting =>
                'Waiting for ${next!.name} · idle ${formatDuration(p.idle(now))}',
            },
            style: t.titleMedium?.copyWith(
              color: AppTheme.stateInk(
                p.state,
                p.idle(now) > Duration(minutes: store.shop.stallMinutes),
                scheme,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Lead ${formatDuration(p.leadTime(now))} · work '
            '${formatDuration(p.workTime(now))} · waiting '
            '${formatDuration(p.waitTime(now))}',
          ),
          const SizedBox(height: 16),
          Text('Route', style: t.titleMedium),
          for (final o in p.ops) _OpTile(op: o, now: now),
          const SizedBox(height: 16),
          if (next != null) ...[
            FilledButton(
              onPressed: () =>
                  _report(context, store.scan(jobPayload(job.number))),
              child: Text(
                next.status == OpStatus.running
                    ? 'Finish ${next.name} now'
                    : 'Start ${next.name} now',
              ),
            ),
            const SizedBox(height: 8),
            if (next.status == OpStatus.pending)
              OutlinedButton(
                onPressed: () => _report(context, store.skip(job, next.seq)),
                child: Text('Skip ${next.name} (not needed)'),
              ),
            const SizedBox(height: 8),
          ],
          if (events.isNotEmpty)
            OutlinedButton(
              onPressed: () async {
                final ok = await store.undo(events.last);
                if (context.mounted) {
                  _say(context, ok ? 'Last scan removed.' : 'Nothing to undo.');
                }
              },
              child: Text(
                'Undo last scan (${events.last.kind.code} '
                '${job.route[events.last.seq - 1]}, '
                '${formatClock(events.last.at)})',
              ),
            ),
          const SizedBox(height: 24),
          Text('Traveler', style: t.titleMedium),
          const SizedBox(height: 8),
          Center(child: QrView(data: jobPayload(job.number), size: 220)),
          const SizedBox(height: 4),
          const Center(child: Text('Job QR — scan for the next step')),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => _shareTraveler(context),
            icon: const Icon(Icons.print_outlined),
            label: const Text('Share traveler to print'),
          ),
          const SizedBox(height: 4),
          const Text(
            'An SVG page with the job QR and one QR per operation. Open it in '
            'a browser and print, then attach it to the job.',
          ),
        ],
      ),
    );
  }
}

class _OpTile extends StatelessWidget {
  const _OpTile({required this.op, required this.now});

  final OpProgress op;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (icon, ink) = switch (op.status) {
      OpStatus.done => (Icons.check_circle, AppTheme.runningInk(scheme)),
      OpStatus.running => (Icons.play_circle, AppTheme.runningInk(scheme)),
      OpStatus.skipped => (
        Icons.remove_circle_outline,
        scheme.onSurfaceVariant,
      ),
      OpStatus.pending => (
        Icons.radio_button_unchecked,
        scheme.onSurfaceVariant,
      ),
    };
    String who(String s) => s.isEmpty ? '' : ' ($s)';
    final detail = switch (op.status) {
      OpStatus.done =>
        '${formatDayClock(op.startedAt!)}${who(op.startedBy)} → '
            '${formatClock(op.endedAt!)}${who(op.endedBy)} · '
            '${formatDuration(op.worked(now))}',
      OpStatus.running =>
        'Started ${formatDayClock(op.startedAt!)}${who(op.startedBy)} · '
            '${formatDuration(op.worked(now))} so far',
      OpStatus.skipped => 'Skipped ${formatDayClock(op.endedAt!)}',
      OpStatus.pending => 'Not started',
    };
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: ink),
      title: Text('${op.seq}. ${op.name}'),
      subtitle: Text(detail),
    );
  }
}
