import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../data/workshop_store.dart';
import 'app_scope.dart';
import 'theme.dart';

/// Where operators scan. The camera reads the traveler's QR; a USB or
/// Bluetooth barcode scanner, or a person typing the job number, goes in the
/// text field. Both take the same path into the log.
class ScanScreen extends StatefulWidget {
  const ScanScreen({required this.useCamera, super.key});

  final bool useCamera;

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final _typed = TextEditingController();
  final _operator = TextEditingController();
  final _focus = FocusNode();
  MobileScannerController? _camera;

  ScanResult? _last;
  String? _lastRaw;
  DateTime? _lastRawAt;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.useCamera) {
      _camera = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_operator.text.isEmpty) {
      _operator.text = WorkshopScope.read(context).operator;
    }
  }

  @override
  void dispose() {
    _typed.dispose();
    _operator.dispose();
    _focus.dispose();
    _camera?.dispose();
    super.dispose();
  }

  Future<void> _handle(String raw, {bool fromCamera = false}) async {
    final text = raw.trim();
    if (text.isEmpty || _busy) return;
    // The camera reports the same card many times a second while it is in
    // view; one read per card per few seconds is what the operator meant.
    final now = DateTime.now();
    if (fromCamera &&
        text == _lastRaw &&
        _lastRawAt != null &&
        now.difference(_lastRawAt!) < const Duration(seconds: 4)) {
      return;
    }
    _lastRaw = text;
    _lastRawAt = now;

    final store = WorkshopScope.read(context);
    store.operator = _operator.text;
    setState(() => _busy = true);
    final result = await store.scan(text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _last = result;
    });
    _typed.clear();
    if (!fromCamera) _focus.requestFocus();
  }

  Future<void> _undo() async {
    final event = _last?.event;
    if (event == null) return;
    final ok = await WorkshopScope.read(context).undo(event);
    if (!mounted) return;
    setState(() {
      _last = ScanResult(
        ok: ok,
        message: ok
            ? 'Undone. The scan is off the log.'
            : 'Cannot undo: a later scan of this job is already in.',
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final last = _last;
    return Scaffold(
      appBar: AppBar(title: const Text('Scan a traveler')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _operator,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(
              labelText: 'Operator (initials, optional)',
            ),
          ),
          const SizedBox(height: 12),
          if (_camera != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                height: 280,
                child: MobileScanner(
                  controller: _camera,
                  onDetect: (capture) {
                    for (final b in capture.barcodes) {
                      final v = b.rawValue;
                      if (v != null && v.isNotEmpty) {
                        _handle(v, fromCamera: true);
                        break;
                      }
                    }
                  },
                  errorBuilder: (context, error) => Container(
                    color: scheme.surfaceContainerHighest,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.all(16),
                    child: const Text(
                      'The camera is not available. Type the job number, or '
                      'use a USB or Bluetooth scanner in the field below.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            ),
          if (last != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: last.ok
                    ? AppTheme.runningInk(scheme).withValues(alpha: 0.15)
                    : scheme.errorContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    last.message,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (last.event != null) ...[
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: _undo,
                      child: const Text('Undo this scan'),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _typed,
            focusNode: _focus,
            autofocus: !widget.useCamera,
            textInputAction: TextInputAction.go,
            decoration: const InputDecoration(
              labelText: 'Type or scan with a USB scanner',
              helperText:
                  'Job number for the next step, or J-1042 #3 for '
                  'operation 3',
            ),
            onSubmitted: _handle,
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _busy ? null : () => _handle(_typed.text),
            child: const Text('Record'),
          ),
        ],
      ),
    );
  }
}
