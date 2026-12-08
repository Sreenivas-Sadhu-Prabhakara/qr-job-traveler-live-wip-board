import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../domain/export.dart';
import '../domain/format.dart';
import '../domain/job_draft.dart';
import 'app_scope.dart';

/// Shop settings, export, and starting over.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _name;
  late final TextEditingController _stall;
  late final TextEditingController _route;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    final shop = WorkshopScope.read(context).shop;
    _name = TextEditingController(text: shop.shopName);
    _stall = TextEditingController(text: '${shop.stallMinutes}');
    _route = TextEditingController(text: shop.defaultRoute.join('\n'));
    _loaded = true;
  }

  @override
  void dispose() {
    _name.dispose();
    _stall.dispose();
    _route.dispose();
    super.dispose();
  }

  void _say(String text) => ScaffoldMessenger.of(context)
    ..removeCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _save() async {
    final store = WorkshopScope.read(context);
    final stall = int.tryParse(_stall.text.trim());
    final route = parseRoute(_route.text);
    if (stall == null || stall < 1 || stall > 7 * 24 * 60) {
      _say('Stall time must be a whole number of minutes, 1 to 10080.');
      return;
    }
    if (route.isEmpty || route.length > maxRouteSteps) {
      _say('The standard route needs 1 to $maxRouteSteps operations.');
      return;
    }
    await store.setShopName(_name.text);
    await store.setStallMinutes(stall);
    await store.setDefaultRoute(route);
    if (mounted) _say('Saved.');
  }

  Future<void> _share(String fileName, String csv) async {
    try {
      await SharePlus.instance.share(
        ShareParams(
          subject: fileName,
          files: [
            XFile.fromData(
              utf8.encode(csv),
              mimeType: 'text/csv',
              name: fileName,
            ),
          ],
          fileNameOverrides: [fileName],
        ),
      );
    } on Exception {
      if (mounted) _say('Could not open the share sheet.');
    }
  }

  Future<void> _deleteAll() async {
    final store = WorkshopScope.read(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete every job and scan?'),
        content: const Text(
          'There is no copy anywhere else. Export first if you need the '
          'history.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete everything'),
          ),
        ],
      ),
    );
    if (yes != true) return;
    await store.deleteEverything();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final store = WorkshopScope.of(context);
    final today = formatIsoDate(store.now());
    return Scaffold(
      appBar: AppBar(title: const Text('Settings and export')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _name,
            decoration: const InputDecoration(
              labelText: 'Shop name (printed on travelers)',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _stall,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Flag a part as stalled after (minutes idle)',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _route,
            minLines: 4,
            maxLines: null,
            decoration: const InputDecoration(
              labelText: 'Standard route for new jobs, one per line',
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(onPressed: _save, child: const Text('Save settings')),
          const SizedBox(height: 24),
          Text('Export', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () =>
                _share('scan-log-$today.csv', exportScanLog(store.shop)),
            child: const Text('Scan log (CSV)'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => _share(
              'job-summary-$today.csv',
              exportJobSummary(store.shop, store.now()),
            ),
            child: const Text('Job summary with lead, work and wait (CSV)'),
          ),
          const SizedBox(height: 8),
          const Text(
            'Everything stays on this phone. Export is the only backup.',
          ),
          const SizedBox(height: 24),
          OutlinedButton(
            onPressed: _deleteAll,
            child: const Text('Delete everything on this phone'),
          ),
        ],
      ),
    );
  }
}
