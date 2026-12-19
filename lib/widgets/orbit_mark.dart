import 'package:flutter/material.dart';

/// The RetailOrbit mark: a planet, its tilted orbit and an amber satellite.
class OrbitMark extends StatelessWidget {
  final double width;
  final Color color;
  const OrbitMark({super.key, this.width = 32, this.color = Colors.white});

  @override
  Widget build(BuildContext context) => CustomPaint(
      size: Size(width, width * 30 / 38), painter: _OrbitPainter(color));
}

class _OrbitPainter extends CustomPainter {
  final Color color;
  const _OrbitPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 38, size.height / 30);
    canvas.save();
    canvas.translate(19, 15);
    canvas.rotate(-24 * 3.1415926535 / 180);
    canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 32, height: 15),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.3);
    canvas.restore();
    canvas.drawCircle(const Offset(18, 15), 4.8, Paint()..color = color);
    canvas.drawCircle(
        const Offset(30, 7.5), 2.7, Paint()..color = const Color(0xFFFBB03B));
  }

  @override
  bool shouldRepaint(_OrbitPainter old) => old.color != color;
}
