import 'dart:math';
import 'package:flutter/material.dart';
import 'api.dart';
import 'main.dart';

const tints = [Color(0xFFFFB4A2), Color(0xFF9BF6FF), Color(0xFFCAFFBF), Color(0xFFD0BFFF), Color(0xFFFFD6A5), Color(0xFFFFC6FF)];

Widget avatar(int id, String name, {String? picture, double r = 32}) => CircleAvatar(
      radius: r + 3,
      backgroundColor: Colors.white,
      child: CircleAvatar(
        radius: r,
        backgroundColor: tints[id % tints.length],
        foregroundColor: charcoal,
        backgroundImage: picture == null ? null : NetworkImage('$base$picture'),
        child: picture == null ? Text(name.substring(0, min(2, name.length)).toUpperCase(), style: const TextStyle(fontWeight: FontWeight.w800)) : null,
      ),
    );

class Logo extends StatelessWidget {
  const Logo(this.size, {super.key});
  final double size;
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _LogoPainter());
}

class _LogoPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 48);
    c.drawCircle(const Offset(24, 24), 24, Paint()..color = charcoal);
    final handle = Path()..moveTo(18, 17)..lineTo(18, 15)..arcToPoint(const Offset(30, 15), radius: const Radius.circular(6))..lineTo(30, 17);
    c.drawPath(handle, Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 3);
    c.drawRRect(RRect.fromLTRBR(11, 16, 37, 40, const Radius.circular(8)), Paint()..color = yellow);
    final b = TextPainter(
        text: const TextSpan(text: 'B', style: TextStyle(color: charcoal, fontSize: 21, fontWeight: FontWeight.w800)),
        textDirection: TextDirection.ltr)..layout();
    b.paint(c, Offset(24 - b.width / 2, 28 - b.height / 2));
  }

  @override
  bool shouldRepaint(_) => false;
}

class Rings extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()..color = charcoal.withValues(alpha: .12)..style = PaintingStyle.stroke..strokeWidth = 1.5;
    for (final d in [.75, 1.02]) {
      final box = Rect.fromCircle(center: s.center(Offset.zero), radius: s.width * d / 2);
      for (var a = 0.0; a < 2 * pi; a += .08) {
        c.drawArc(box, a, .045, false, p);
      }
    }
  }

  @override
  bool shouldRepaint(_) => false;
}
