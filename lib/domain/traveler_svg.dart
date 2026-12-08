/// The printable traveler (route card) for a job, as one SVG document.
///
/// SVG because every phone browser opens it and prints it at full sharpness,
/// with no PDF library in the app. The page is A4 portrait width; a long
/// route makes the page taller rather than shrinking the codes.
///
/// Layout: the job details and the job QR at the top, then one row per
/// operation with its own QR and blank boxes for start, finish and initials,
/// so the card still works as a paper traveler if the phone is not to hand.
library;

import 'package:qr/qr.dart';

import 'format.dart';
import 'model.dart';
import 'payload.dart';

/// The QR modules for [text], as rows of dark (true) and light (false).
/// Medium error correction survives an oily thumbprint on the card.
List<List<bool>> qrMatrix(String text) {
  final image = QrImage(
    QrCode(
      payload: QrPayload.fromString(text),
      errorCorrectLevel: QrErrorCorrectLevel.medium,
    ),
  );
  final n = image.moduleCount;
  return [
    for (var r = 0; r < n; r++)
      [for (var c = 0; c < n; c++) image.isDark(r, c)],
  ];
}

/// Escapes text for SVG element content and attribute values.
String xmlEscape(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&apos;');

/// One QR as a single path, at ([x], [y]), [size] wide including the
/// four-module quiet zone the standard asks for.
String _qrSvg(String text, double x, double y, double size) {
  final m = qrMatrix(text);
  final n = m.length;
  final cell = size / (n + 8);
  final b = StringBuffer();
  for (var r = 0; r < n; r++) {
    for (var c = 0; c < n; c++) {
      if (m[r][c]) b.write('M${c + 4} ${r + 4}h1v1h-1z');
    }
  }
  return '<g transform="translate(${_n(x)} ${_n(y)}) scale(${_n(cell)})">'
      '<rect width="${n + 8}" height="${n + 8}" fill="#fff"/>'
      '<path d="$b" fill="#000" shape-rendering="crispEdges"/></g>';
}

String _n(double v) => v.toStringAsFixed(2).replaceAll(RegExp(r'\.?0+$'), '');

String _text(
  double x,
  double y,
  String s, {
  int size = 14,
  bool bold = false,
  String anchor = 'start',
}) =>
    '<text x="${_n(x)}" y="${_n(y)}" font-size="$size"'
    '${bold ? ' font-weight="700"' : ''}'
    '${anchor == 'start' ? '' : ' text-anchor="$anchor"'}>'
    '${xmlEscape(s)}</text>';

/// The traveler for [job]. [shopName] heads the card when set.
String travelerSvg(Job job, {String shopName = ''}) {
  const width = 794.0; // A4 at 96 dpi
  const margin = 36.0;
  const headerHeight = 230.0;
  const rowHeight = 112.0;
  const qrSize = 100.0;
  final height = headerHeight + 48 + rowHeight * job.route.length + margin;

  final out = StringBuffer()
    ..write(
      '<svg xmlns="http://www.w3.org/2000/svg" width="${_n(width)}" '
      'height="${_n(height)}" viewBox="0 0 ${_n(width)} ${_n(height)}" '
      'font-family="Helvetica, Arial, sans-serif" fill="#000">',
    )
    ..write('<title>${xmlEscape('Traveler ${job.number}')}</title>')
    ..write('<rect width="100%" height="100%" fill="#fff"/>');

  // Header: shop, job number, details, and the job QR at the right.
  final shop = shopName.trim().isEmpty ? 'JOB TRAVELER' : shopName.trim();
  out
    ..write(_text(margin, 52, shop, size: 16, bold: true))
    ..write(
      _text(
        margin,
        100,
        job.number,
        size: job.number.length > 14 ? 28 : 40,
        bold: true,
      ),
    )
    ..write(_text(margin, 132, 'Part: ${job.part}', size: 17))
    ..write(
      _text(
        margin,
        158,
        'Customer: ${job.customer.isEmpty ? '—' : job.customer}'
        ' · Qty: ${job.quantity}',
        size: 15,
      ),
    )
    ..write(
      _text(
        margin,
        182,
        'Released ${formatIsoDate(job.createdAt)} '
        '${formatClock(job.createdAt)} · ${job.route.length} operations',
        size: 13,
      ),
    );
  if (job.note.isNotEmpty) {
    out.write(_text(margin, 206, 'Note: ${job.note}', size: 13));
  }
  const jobQr = 150.0;
  out
    ..write(_qrSvg(jobPayload(job.number), width - margin - jobQr, 24, jobQr))
    ..write(
      _text(
        width - margin - jobQr / 2,
        24 + jobQr + 14,
        'Scan: next step',
        size: 11,
        anchor: 'middle',
      ),
    );

  // Table header.
  var y = headerHeight;
  final cols = [margin, margin + 44, margin + 150, 430.0, 540.0, 650.0];
  out
    ..write(
      '<rect x="${_n(margin)}" y="${_n(y)}" width="${_n(width - 2 * margin)}" '
      'height="40" fill="#eee" stroke="#000"/>',
    )
    ..write(_text(cols[0] + 8, y + 26, '#', bold: true))
    ..write(_text(cols[1] + 8, y + 26, 'Scan', bold: true))
    ..write(_text(cols[2] + 8, y + 26, 'Operation', bold: true))
    ..write(_text(cols[3] + 8, y + 26, 'Start', bold: true))
    ..write(_text(cols[4] + 8, y + 26, 'Finish', bold: true))
    ..write(_text(cols[5] + 8, y + 26, 'Initials', bold: true));
  y += 40;

  for (var i = 0; i < job.route.length; i++) {
    final seq = i + 1;
    out
      ..write(
        '<rect x="${_n(margin)}" y="${_n(y)}" '
        'width="${_n(width - 2 * margin)}" height="${_n(rowHeight)}" '
        'fill="none" stroke="#000"/>',
      )
      ..write(
        _text(
          cols[0] + 10,
          y + rowHeight / 2 + 8,
          '$seq',
          size: 22,
          bold: true,
        ),
      )
      ..write(
        _qrSvg(operationPayload(job.number, seq), cols[1] + 3, y + 6, qrSize),
      )
      ..write(
        _text(
          cols[2] + 8,
          y + rowHeight / 2 + 7,
          job.route[i],
          size: job.route[i].length > 20 ? 13 : 19,
          bold: true,
        ),
      );
    for (final x in cols.sublist(1)) {
      out.write(
        '<line x1="${_n(x)}" y1="${_n(y)}" x2="${_n(x)}" '
        'y2="${_n(y + rowHeight)}" stroke="#000"/>',
      );
    }
    y += rowHeight;
  }

  out.write('</svg>');
  return out.toString();
}
