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
  return Container(
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 3))],
    ),
    child: CircleAvatar(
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
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: r * 0.62),
              )
            : null,
      ),
    ),
  );
}

IconData categoryIcon(String? category) => switch ((category ?? '').toLowerCase()) {
      'shoes' => Icons.directions_run_rounded,
      'phones' => Icons.smartphone_rounded,
      'electronics' => Icons.headphones_rounded,
      'clothes' => Icons.checkroom_rounded,
      'bags' => Icons.work_outline_rounded,
      'accessories' => Icons.watch_rounded,
      _ => Icons.shopping_bag_rounded,
    };

List<Color> categoryGradient(String? category) => switch ((category ?? '').toLowerCase()) {
      'shoes' => const [Color(0xFF2B2D42), Color(0xFF4A4E69)],
      'phones' => const [Color(0xFF1B263B), Color(0xFF415A77)],
      'electronics' => const [Color(0xFF240046), Color(0xFF5A189A)],
      'clothes' => const [Color(0xFF3D2B1F), Color(0xFF6F4E37)],
      'bags' => const [Color(0xFF1D3557), Color(0xFF457B9D)],
      'accessories' => const [Color(0xFF2D3A3A), Color(0xFF4A6B6B)],
      _ => const [Color(0xFF232327), Color(0xFF3A3A42)],
    };

/// Rich product visual: loads network photo when available, or renders a
/// designed category-themed gradient card with subtle pattern & icon.
class ProductArtwork extends StatelessWidget {
  const ProductArtwork({
    required this.name,
    required this.category,
    this.photoUrl,
    this.subtitle,
    this.iconSize = 44,
    super.key,
  });

  final String name;
  final String? category;
  final String? photoUrl;
  final String? subtitle;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    if (photoUrl != null && photoUrl!.isNotEmpty) {
      return Image.network(
        '$base$photoUrl',
        width: double.infinity,
        height: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _styledPlaceholder(),
      );
    }
    return _styledPlaceholder();
  }

  Widget _styledPlaceholder() {
    final colors = categoryGradient(category);
    final icon = categoryIcon(category);
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -16,
            bottom: -16,
            child: Icon(icon, size: iconSize * 2.3, color: Colors.white.withValues(alpha: 0.06)),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: yellow.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                      border: Border.all(color: yellow.withValues(alpha: 0.35)),
                    ),
                    child: Icon(icon, size: iconSize * 0.72, color: yellow),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class Logo extends StatelessWidget {
  const Logo(this.size, {super.key});
  final double size;
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _LogoPainter());
}

/// Animated Buddy bag mascot with eyes that look left and right (matches HTML prototype).
class BuddyMascot extends StatefulWidget {
  const BuddyMascot({this.width = 200, this.filled = true, super.key});
  final double width;
  final bool filled;

  @override
  State<BuddyMascot> createState() => _BuddyMascotState();
}

class _BuddyMascotState extends State<BuddyMascot> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 5),
  )..repeat();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _ctrl,
        builder: (_, __) {
          final t = _ctrl.value;
          final dx = t < 0.3
              ? (t / 0.3) * 7.0
              : t < 0.6
                  ? 7.0 - ((t - 0.3) / 0.3) * 14.0
                  : -7.0 + ((t - 0.6) / 0.4) * 7.0;
          return CustomPaint(
            size: Size(widget.width, widget.width * 0.65),
            painter: _MascotPainter(dx: dx, filled: widget.filled),
          );
        },
      );
}

class _MascotPainter extends CustomPainter {
  _MascotPainter({required this.dx, required this.filled});
  final double dx;
  final bool filled;

  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 200);
    final stroke = Paint()
      ..color = charcoal
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;

    final handle = Path()
      ..moveTo(72, 34)
      ..cubicTo(72, 4, 128, 4, 128, 34);
    c.drawPath(handle, stroke);

    if (filled) {
      c.drawRRect(RRect.fromLTRBR(8, 30, 192, 130, const Radius.circular(46)), Paint()..color = yellow);
    }

    final brow = Paint()
      ..color = charcoal
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    c.drawPath(Path()..moveTo(42, 50)..quadraticBezierTo(58, 38, 74, 50), brow);
    c.drawPath(Path()..moveTo(126, 50)..quadraticBezierTo(142, 38, 158, 50), brow);

    c.drawCircle(const Offset(62, 86), 32, Paint()..color = Colors.white);
    c.drawCircle(const Offset(138, 86), 32, Paint()..color = Colors.white);

    c.drawCircle(Offset(62 + dx, 88), 18, Paint()..color = charcoal);
    c.drawCircle(Offset(138 + dx, 88), 18, Paint()..color = charcoal);

    c.drawCircle(Offset(55 + dx, 80), 6, Paint()..color = Colors.white);
    c.drawCircle(Offset(131 + dx, 80), 6, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_MascotPainter old) => old.dx != dx || old.filled != filled;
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
      ..color = yellow.withValues(alpha: .22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    for (final d in [.48, .75, 1.02]) {
      final box = Rect.fromCircle(center: s.center(Offset.zero), radius: min(s.width, s.height) * d / 2);
      for (var a = 0.0; a < 2 * pi; a += .09) {
        c.drawArc(box, a, .048, false, p);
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
                decoration: const BoxDecoration(color: softDark, shape: BoxShape.circle),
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
