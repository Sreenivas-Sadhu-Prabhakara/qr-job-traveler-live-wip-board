import 'package:flutter/material.dart';

import '../domain/job_draft.dart';
import 'app_scope.dart';
import 'job_screen.dart';

/// Releasing a job to the floor: its number, the part, and its route.
class NewJobScreen extends StatefulWidget {
  const NewJobScreen({super.key});

  @override
  State<NewJobScreen> createState() => _NewJobScreenState();
}

class _NewJobScreenState extends State<NewJobScreen> {
  final _number = TextEditingController();
  final _part = TextEditingController();
  final _customer = TextEditingController();
  final _qty = TextEditingController(text: '1');
  final _route = TextEditingController();
  final _note = TextEditingController();
  bool _tried = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_route.text.isEmpty) {
      _route.text = WorkshopScope.read(context).shop.defaultRoute.join('\n');
    }
  }

  @override
  void dispose() {
    for (final c in [_number, _part, _customer, _qty, _route, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  JobDraft get _draft => JobDraft(
    number: _number.text,
    part: _part.text,
    customer: _customer.text,
    quantity: _qty.text,
    route: _route.text,
    note: _note.text,
  );

  Future<void> _save() async {
    final store = WorkshopScope.read(context);
    setState(() => _tried = true);
    final job = await store.createJob(_draft);
    if (job == null || !mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => JobScreen(jobId: job.id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shop = WorkshopScope.of(context).shop;
    final problems = _tried ? _draft.problems(shop) : const <String>[];
    final steps = parseRoute(_route.text);
    Widget field(
      TextEditingController c,
      String label, {
      TextInputType? type,
      int lines = 1,
      String? helper,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        keyboardType: type,
        minLines: lines,
        maxLines: lines == 1 ? 1 : null,
        decoration: InputDecoration(labelText: label, helperText: helper),
        onChanged: (_) => setState(() {}),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('New job')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          field(
            _number,
            'Job number',
            helper: 'Printed on the traveler, e.g. J-1042',
          ),
          field(_part, 'Part (name or drawing no.)'),
          field(_customer, 'Customer (optional)'),
          field(_qty, 'Quantity', type: TextInputType.number),
          field(
            _route,
            'Route — one operation per line',
            type: TextInputType.multiline,
            lines: 5,
            helper:
                '${steps.length} operation${steps.length == 1 ? '' : 's'}: '
                '${steps.join(' → ')}',
          ),
          field(_note, 'Note (optional)'),
          for (final p in problems)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                p,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          const SizedBox(height: 8),
          FilledButton(onPressed: _save, child: const Text('Create job')),
        ],
      ),
    );
  }
}
