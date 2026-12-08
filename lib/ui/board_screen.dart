import 'dart:async';

import 'package:flutter/material.dart';

import '../domain/board.dart';
import '../domain/format.dart';
import '../domain/progress.dart';
import 'app_scope.dart';
import 'job_screen.dart';
import 'new_job_screen.dart';
import 'scan_screen.dart';
import 'settings_screen.dart';
import 'theme.dart';

/// The live WIP board: the first screen, and the answer to "where is my
/// part?". Idle times are recomputed every 30 seconds.
class BoardScreen extends StatefulWidget {
  const BoardScreen({required this.useCamera, super.key});

  final bool useCamera;

  @override
  State<BoardScreen> createState() => _BoardScreenState();
}

class _BoardScreenState extends State<BoardScreen> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  // Refresh on the way back, so idle times are current, not 30 s old.
  Future<void> _open(Widget screen) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => screen));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final store = WorkshopScope.of(context);
    final now = store.now();
    final board = buildBoard(store.shop, now);
    final scheme = Theme.of(context).colorScheme;
    final name = store.shop.shopName;

    return Scaffold(
      appBar: AppBar(
        title: Text(name.isEmpty ? 'WIP Board' : name),
        actions: [
          IconButton(
            tooltip: 'New job',
            icon: const Icon(Icons.add_box_outlined),
            onPressed: () => _open(const NewJobScreen()),
          ),
          IconButton(
            tooltip: 'Settings and export',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => _open(const SettingsScreen()),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _open(ScanScreen(useCamera: widget.useCamera)),
        icon: const Icon(Icons.qr_code_scanner),
        label: const Text('Scan'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          if (store.saveError != null)
            _Banner(text: store.saveError!, color: scheme.errorContainer),
          if (!store.isPersistent)
            _Banner(
              text:
                  'This phone gave the app no storage: scans are kept only '
                  'until the app closes.',
              color: scheme.errorContainer,
            ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Count('Open', board.open, scheme.onSurface),
              _Count('Running', board.running, AppTheme.runningInk(scheme)),
              _Count('Idle', board.idle, AppTheme.waitingInk(scheme)),
              _Count('Stalled', board.stalled, AppTheme.stalledInk(scheme)),
              _Count('Done today', board.finishedOn(now), scheme.onSurface),
            ],
          ),
          const SizedBox(height: 16),
          if (board.rows.isNotEmpty) ...[
            Text(
              'By operation',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            _StationStrip(board.stations),
            const SizedBox(height: 16),
          ],
          Text(
            'Open jobs · stalled after ${store.shop.stallMinutes} min idle',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          if (board.rows.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Column(
                children: [
                  Text(
                    'No jobs on the floor',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Create a job, print its traveler, and scan it at each '
                    'operation. Every open job shows up here.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () => _open(const NewJobScreen()),
                    icon: const Icon(Icons.add),
                    label: const Text('Create a job'),
                  ),
                ],
              ),
            ),
          for (final row in board.rows)
            _JobCard(
              row: row,
              now: now,
              onTap: () => _open(JobScreen(jobId: row.progress.job.id)),
            ),
          if (board.finished.isNotEmpty) ...[
            const SizedBox(height: 16),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text('Finished (${board.finished.length})'),
              children: [
                for (final p in board.finished.take(50))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${p.job.number} · ${p.job.part}'),
                    subtitle: Text(
                      'Done ${formatDayClock(p.finishedAt!)} · lead '
                      '${formatDuration(p.leadTime(now))}, waiting '
                      '${formatDuration(p.waitTime(now))}',
                    ),
                    onTap: () => _open(JobScreen(jobId: p.job.id)),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(text),
  );
}

class _Count extends StatelessWidget {
  const _Count(this.label, this.value, this.ink);

  final String label;
  final int value;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Container(
      constraints: const BoxConstraints(minWidth: 96),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$value', style: t.headlineMedium?.copyWith(color: ink)),
          Text(label, style: t.bodyMedium),
        ],
      ),
    );
  }
}

class _StationStrip extends StatelessWidget {
  const _StationStrip(this.stations);

  final List<StationLoad> stations;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final s in stations)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              border: Border.all(color: scheme.outlineVariant),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '${s.name}: ${s.running} running · ${s.waiting} waiting',
              semanticsLabel:
                  '${s.name}, ${s.running} running, ${s.waiting} waiting',
            ),
          ),
      ],
    );
  }
}

class _JobCard extends StatelessWidget {
  const _JobCard({required this.row, required this.now, required this.onTap});

  final BoardRow row;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = row.progress;
    final scheme = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final ink = AppTheme.stateInk(p.state, row.stalled, scheme);
    final cur = p.current!;

    final String where;
    final String time;
    switch (p.state) {
      case JobState.running:
        where = 'At ${cur.name}';
        time = 'running ${formatDuration(cur.worked(now))}';
      case JobState.queued:
        where = 'Waiting for ${cur.name} (not started)';
        time = 'idle ${formatDuration(row.idle)}';
      default:
        where =
            'Waiting for ${cur.name}'
            '${p.lastDone == null ? '' : ' · ${p.lastDone!.name} done'}';
        time = 'idle ${formatDuration(row.idle)}';
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: ink, width: row.stalled ? 2 : 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Wraps rather than squeezing on a narrow phone.
              Wrap(
                spacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(p.job.number, style: t.titleLarge),
                  Text(
                    row.stalled ? 'STALLED · $time' : time,
                    style: t.titleMedium?.copyWith(color: ink),
                  ),
                ],
              ),
              Text(
                '${p.job.part}${p.job.customer.isEmpty ? '' : ' · ${p.job.customer}'}'
                ' · qty ${p.job.quantity}',
              ),
              const SizedBox(height: 4),
              Text(where, style: t.bodyLarge?.copyWith(color: ink)),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: p.closedCount / p.ops.length,
                semanticsLabel: 'Operations closed',
              ),
              const SizedBox(height: 4),
              Text('Op ${cur.seq} of ${p.ops.length}', style: t.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}
