import 'dart:math';
import 'package:flutter/material.dart';
import 'api.dart';
import 'main.dart';

const tints = [
  Color(0xFFFFB4A2),
  Color(0xFF9BF6FF),
  Color(0xFFCAFFBF),
  Color(0xFFD0BFFF),
  Color(0xFFFFD6A5),
  Color(0xFFFFC6FF),
];

Widget avatar(int id, String name, {String? picture, double r = 32}) {
  final safeName = name.isEmpty ? 'B' : name;
  return CircleAvatar(
    radius: r + 3,
    backgroundColor: Colors.white,
    child: CircleAvatar(
      radius: r,
      backgroundColor: tints[id.abs() % tints.length],
      foregroundColor: charcoal,
      backgroundImage: picture == null ? null : NetworkImage('$base$picture'),
      child: picture == null
          ? Text(
              safeName.substring(0, min(2, safeName.length)).toUpperCase(),
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: r * 0.65),
            )
          : null,
    ),
  );
}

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
    final handle = Path()
      ..moveTo(18, 17)
      ..lineTo(18, 15)
      ..arcToPoint(const Offset(30, 15), radius: const Radius.circular(6))
      ..lineTo(30, 17);
    c.drawPath(handle, Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 3);
    c.drawRRect(RRect.fromLTRBR(11, 16, 37, 40, const Radius.circular(8)), Paint()..color = yellow);
    final b = TextPainter(
      text: const TextSpan(
        text: 'B',
        style: TextStyle(color: charcoal, fontSize: 21, fontWeight: FontWeight.w800),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    b.paint(c, Offset(24 - b.width / 2, 28 - b.height / 2));
  }

  @override
  bool shouldRepaint(_) => false;
}

/// Official 4-color Google 'G' logo rendered cleanly as vector paths.
class GoogleLogo extends StatelessWidget {
  const GoogleLogo({this.size = 20, super.key});
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _GoogleLogoPainter());
}

class _GoogleLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    canvas.save();
    canvas.scale(s, s);

    // Blue right bar & arc
    final bluePaint = Paint()..color = const Color(0xFF4285F4);
    final bluePath = Path()
      ..moveTo(23.745, 12.27)
      ..cubicTo(23.745, 11.48, 23.675, 10.73, 23.555, 10.0)
      ..lineTo(12.24, 10.0)
      ..lineTo(12.24, 14.51)
      ..lineTo(18.72, 14.51)
      ..cubicTo(18.435, 15.99, 17.585, 17.24, 16.325, 18.09)
      ..lineTo(16.325, 21.09)
      ..lineTo(20.185, 21.09)
      ..cubicTo(22.445, 19.01, 23.745, 15.93, 23.745, 12.27)
      ..close();
    canvas.drawPath(bluePath, bluePaint);

    // Green bottom arc
    final greenPaint = Paint()..color = const Color(0xFF34A853);
    final greenPath = Path()
      ..moveTo(12.24, 24.0)
      ..cubicTo(15.48, 24.0, 18.2, 22.92, 20.185, 21.09)
      ..lineTo(16.325, 18.09)
      ..cubicTo(15.25, 18.81, 13.87, 19.25, 12.24, 19.25)
      ..cubicTo(9.11, 19.25, 6.45, 17.14, 5.5, 14.29)
      ..lineTo(1.52, 14.29)
      ..lineTo(1.52, 17.38)
      ..cubicTo(3.49, 21.3, 7.55, 24.0, 12.24, 24.0)
      ..close();
    canvas.drawPath(greenPath, greenPaint);

    // Yellow left arc
    final yellowPaint = Paint()..color = const Color(0xFFFBBC05);
    final yellowPath = Path()
      ..moveTo(5.5, 14.29)
      ..cubicTo(5.26, 13.57, 5.12, 12.8, 5.12, 12.0)
      ..cubicTo(5.12, 11.2, 5.26, 10.43, 5.5, 9.71)
      ..lineTo(5.5, 6.62)
      ..lineTo(1.52, 6.62)
      ..cubicTo(0.71, 8.23, 0.24, 10.06, 0.24, 12.0)
      ..cubicTo(0.24, 13.94, 0.71, 15.77, 1.52, 17.38)
      ..lineTo(5.5, 14.29)
      ..close();
    canvas.drawPath(yellowPath, yellowPaint);

    // Red top arc
    final redPaint = Paint()..color = const Color(0xFFEA4335);
    final redPath = Path()
      ..moveTo(12.24, 4.75)
      ..cubicTo(14.01, 4.75, 15.59, 5.36, 16.84, 6.55)
      ..lineTo(20.27, 3.12)
      ..cubicTo(18.19, 1.19, 15.48, 0.0, 12.24, 0.0)
      ..cubicTo(7.55, 0.0, 3.49, 2.7, 1.52, 6.62)
      ..lineTo(5.5, 9.71)
      ..cubicTo(6.45, 6.86, 9.11, 4.75, 12.24, 4.75)
      ..close();
    canvas.drawPath(redPath, redPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(_) => false;
}

class Rings extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = charcoal.withValues(alpha: .12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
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

class BuddyLoadingState extends StatelessWidget {
  const BuddyLoadingState({this.message = 'Loading...', super.key});
  final String message;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 34,
                height: 34,
                child: CircularProgressIndicator(color: yellow, strokeWidth: 3),
              ),
              const SizedBox(height: 14),
              Text(message, style: const TextStyle(color: Colors.white70, fontSize: 14)),
            ],
          ),
        ),
      );
}

class BuddyEmptyState extends StatelessWidget {
  const BuddyEmptyState({
    required this.icon,
    required this.title,
    this.subtitle,
    this.action,
    super.key,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: softDark, shape: BoxShape.circle),
                child: Icon(icon, size: 34, color: yellow),
              ),
              const SizedBox(height: 14),
              Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              if (subtitle != null) ...[
                const SizedBox(height: 6),
                Text(subtitle!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white60, fontSize: 13)),
              ],
              if (action != null) ...[
                const SizedBox(height: 16),
                action!,
              ],
            ],
          ),
        ),
      );
}

class BuddyErrorState extends StatelessWidget {
  const BuddyErrorState({required this.message, this.onRetry, super.key});
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: Colors.red.withValues(alpha: 0.15), shape: BoxShape.circle),
                child: const Icon(Icons.error_outline, size: 34, color: Colors.redAccent),
              ),
              const SizedBox(height: 14),
              Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              if (onRetry != null) ...[
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Try again'),
                ),
              ],
            ],
          ),
        ),
      );
}
