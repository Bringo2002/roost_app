import 'package:flutter/material.dart';

/// The line icons of the quick filter pills, drawn on a 24 by 24 grid.
enum QuickFilterIcon { home, shield, document, pin }

class QuickFilterIconPainter extends CustomPainter {
  const QuickFilterIconPainter({required this.icon, required this.color});

  final QuickFilterIcon icon;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    canvas.drawPath(
      switch (icon) {
        QuickFilterIcon.home => _home(),
        QuickFilterIcon.shield => _shield(),
        QuickFilterIcon.document => _document(),
        QuickFilterIcon.pin => _pin(),
      },
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  static Path _home() => Path()
    // Roof, walls and door.
    ..moveTo(2, 11.5)
    ..lineTo(12, 3.5)
    ..lineTo(22, 11.5)
    ..moveTo(4.5, 10)
    ..lineTo(4.5, 21)
    ..lineTo(19.5, 21)
    ..lineTo(19.5, 10)
    ..moveTo(9.5, 21)
    ..lineTo(9.5, 15)
    ..lineTo(14.5, 15)
    ..lineTo(14.5, 21);

  static Path _shield() => Path()
    ..moveTo(12, 2.5)
    ..lineTo(20.5, 5.8)
    ..lineTo(20.5, 11.5)
    ..cubicTo(20.5, 16.8, 17, 20, 12, 22)
    ..cubicTo(7, 20, 3.5, 16.8, 3.5, 11.5)
    ..lineTo(3.5, 5.8)
    ..close()
    ..moveTo(8, 11.8)
    ..lineTo(11, 14.8)
    ..lineTo(16.2, 9.4);

  static Path _document() => Path()
    // Page with a folded corner, left open where the badge sits.
    ..moveTo(11, 20.5)
    ..lineTo(4, 20.5)
    ..lineTo(4, 2.5)
    ..lineTo(13.5, 2.5)
    ..lineTo(19, 8)
    ..lineTo(19, 10.5)
    ..moveTo(13.5, 2.5)
    ..lineTo(13.5, 8)
    ..lineTo(19, 8)
    ..moveTo(7.5, 12)
    ..lineTo(14.5, 12)
    ..moveTo(7.5, 15.5)
    ..lineTo(11, 15.5)
    // Check badge.
    ..addOval(Rect.fromCircle(center: const Offset(17.5, 17.5), radius: 4.8))
    ..moveTo(15.4, 17.6)
    ..lineTo(16.9, 19.1)
    ..lineTo(19.7, 16.2);

  static Path _pin() => Path()
    ..moveTo(12, 22)
    ..cubicTo(7, 16.8, 4, 13.5, 4, 10)
    ..arcToPoint(const Offset(20, 10), radius: const Radius.circular(8))
    ..cubicTo(20, 13.5, 17, 16.8, 12, 22)
    ..addOval(Rect.fromCircle(center: const Offset(12, 10), radius: 4.3))
    ..moveTo(10, 10.1)
    ..lineTo(11.5, 11.6)
    ..lineTo(14.2, 8.8);

  @override
  bool shouldRepaint(QuickFilterIconPainter oldDelegate) =>
      oldDelegate.icon != icon || oldDelegate.color != color;
}
