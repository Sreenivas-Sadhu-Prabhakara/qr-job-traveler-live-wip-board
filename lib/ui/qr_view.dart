import 'package:flutter/material.dart';

import '../domain/traveler_svg.dart';

/// Draws a QR code on screen from the same module matrix the printed
/// traveler uses, with the standard four-module quiet zone. Always black on
/// white, whatever the theme, because scanners need the contrast.
class QrView extends StatelessWidget {
  const QrView({required this.data, this.size = 200, super.key});

  final String data;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'QR code for $data',
    image: true,
    child: CustomPaint(
      size: Size.square(size),
      painter: _QrPainter(qrMatrix(data)),
    ),
  );
}

class _QrPainter extends CustomPainter {
  _QrPainter(this.matrix);

  final List<List<bool>> matrix;

  @override
  void paint(Canvas canvas, Size size) {
    final n = matrix.length;
    final cell = size.width / (n + 8);
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    final dark = Paint()..color = Colors.black;
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        if (matrix[r][c]) {
          canvas.drawRect(
            Rect.fromLTWH((c + 4) * cell, (r + 4) * cell, cell, cell),
            dark,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter old) => old.matrix != matrix;
}
