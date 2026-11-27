import 'package:flutter/material.dart';

/// 透明图底衬：棋盘格，让 PNG 的透明区域一眼可辨（和设计软件一致）。
class Checkerboard extends StatelessWidget {
  const Checkerboard({super.key, this.cell = 9, this.radius = 0});

  final double cell;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final light = isDark ? const Color(0xFF22292C) : const Color(0xFFF2F2ED);
    final dark = isDark ? const Color(0xFF1A2023) : const Color(0xFFE6E6DF);

    return CustomPaint(
      painter: _CheckerPainter(cell: cell, light: light, dark: dark),
      child: const SizedBox.expand(),
    );
  }
}

class _CheckerPainter extends CustomPainter {
  const _CheckerPainter(
      {required this.cell, required this.light, required this.dark});

  final double cell;
  final Color light;
  final Color dark;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = light);

    final paint = Paint()..color = dark;
    final cols = (size.width / cell).ceil();
    final rows = (size.height / cell).ceil();
    for (var y = 0; y < rows; y++) {
      for (var x = 0; x < cols; x++) {
        if ((x + y).isEven) continue;
        canvas.drawRect(
          Rect.fromLTWH(x * cell, y * cell, cell, cell),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_CheckerPainter oldDelegate) =>
      oldDelegate.cell != cell ||
      oldDelegate.light != light ||
      oldDelegate.dark != dark;
}
