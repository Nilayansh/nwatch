import 'package:flutter/material.dart';

class DeckPalette {
  static const Color cream = Color(0xFFF9F6EE);
  static const Color softWhite = Color(0xFFFFFDF7);
  static const Color ink = Color(0xFF232323);
  static const Color sage = Color(0xFF9EE0A2);
  static const Color ochre = Color(0xFFF4B942);
  static const Color peach = Color(0xFFF3BCA6);
  static const Color terracotta = Color(0xFFE07A5F);
  static const Color cyan = Color(0xFF83E1EC);
  static const Color mutedInk = Color(0xFF5A564E);
}

class DotMatrixBackground extends StatelessWidget {
  final Widget child;
  const DotMatrixBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: DeckPalette.cream,
      child: CustomPaint(
        painter: _DotGridPainter(),
        child: child,
      ),
    );
  }
}

class _DotGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = DeckPalette.ink.withValues(alpha: 0.08);
    const step = 18.0;
    for (double y = 10; y < size.height; y += step) {
      for (double x = 10; x < size.width; x += step) {
        canvas.drawCircle(Offset(x, y), 1.1, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class CyberdeckCard extends StatelessWidget {
  final Widget child;
  final Color color;
  final EdgeInsetsGeometry padding;
  final double radius;
  final bool showBrackets;
  final VoidCallback? onTap;

  const CyberdeckCard({
    super.key,
    required this.child,
    this.color = DeckPalette.softWhite,
    this.padding = const EdgeInsets.all(14),
    this.radius = 22,
    this.showBrackets = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final card = Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: DeckPalette.ink, width: 2.2),
        boxShadow: const [
          BoxShadow(
            color: DeckPalette.ink,
            offset: Offset(3, 3),
            blurRadius: 0,
          ),
        ],
      ),
      child: Stack(
        children: [
          Padding(padding: padding, child: child),
          if (showBrackets)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _PcbBracketPainter()),
              ),
            ),
        ],
      ),
    );

    if (onTap == null) return card;
    return GestureDetector(onTap: onTap, child: card);
  }
}

class _PcbBracketPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = DeckPalette.ink.withValues(alpha: 0.45)
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;
    const m = 8.0;
    const l = 7.0;
    // Top-left & bottom-right tiny PCB corner ticks
    canvas.drawLine(const Offset(m, m + l), const Offset(m, m), p);
    canvas.drawLine(const Offset(m, m), const Offset(m + l, m), p);
    canvas.drawLine(
      Offset(size.width - m - l, size.height - m),
      Offset(size.width - m, size.height - m),
      p,
    );
    canvas.drawLine(
      Offset(size.width - m, size.height - m - l),
      Offset(size.width - m, size.height - m),
      p,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class CyberButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color color;
  final VoidCallback? onPressed;
  final bool compact;

  const CyberButton({
    super.key,
    required this.label,
    this.icon,
    this.color = DeckPalette.ochre,
    this.onPressed,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final disabled = onPressed == null;
    return GestureDetector(
      onTap: onPressed,
      child: Opacity(
        opacity: disabled ? 0.45 : 1.0,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 12 : 16,
            vertical: compact ? 9 : 12,
          ),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: DeckPalette.ink, width: 2.0),
            boxShadow: const [
              BoxShadow(color: DeckPalette.ink, offset: Offset(2, 2)),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: compact ? 16 : 18, color: DeckPalette.ink),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  color: DeckPalette.ink,
                  fontWeight: FontWeight.w800,
                  fontSize: compact ? 12 : 14,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Cozy hand-drawn indie cartoon cyberdeck buddy inspired by risograph zines.
class CozyCyberMascot extends StatelessWidget {
  final bool connected;
  const CozyCyberMascot({super.key, required this.connected});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 82,
      height: 82,
      child: CustomPaint(painter: _MascotPainter(connected: connected)),
    );
  }
}

class _MascotPainter extends CustomPainter {
  final bool connected;
  _MascotPainter({required this.connected});

  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()
      ..color = DeckPalette.ink
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final fillSkin = Paint()..color = const Color(0xFFF6D6BE);
    final fillShirt = Paint()..color = DeckPalette.ochre;
    final fillBeanie = Paint()..color = DeckPalette.sage;
    final fillWhite = Paint()..color = DeckPalette.softWhite;

    // Tiny cyber antenna on beanie
    canvas.drawLine(const Offset(42, 16), const Offset(48, 5), ink);
    canvas.drawCircle(
      const Offset(49, 4),
      3.2,
      Paint()..color = connected ? DeckPalette.cyan : DeckPalette.peach,
    );
    canvas.drawCircle(const Offset(49, 4), 3.2, ink);

    // Beanie
    final beanieRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(25, 13, 30, 14),
      const Radius.circular(10),
    );
    canvas.drawRRect(beanieRect, fillBeanie);
    canvas.drawRRect(beanieRect, ink);

    // Lanky arms
    if (connected) {
      // Waving / zen arms
      canvas.drawLine(const Offset(24, 56), const Offset(10, 44), ink);
      canvas.drawLine(const Offset(56, 56), const Offset(70, 40), ink);
    } else {
      canvas.drawLine(const Offset(24, 56), const Offset(13, 66), ink);
      canvas.drawLine(const Offset(56, 56), const Offset(67, 66), ink);
    }

    // Shirt / body
    final body = RRect.fromRectAndRadius(
      const Rect.fromLTWH(24, 50, 32, 24),
      const Radius.circular(9),
    );
    canvas.drawRRect(body, fillShirt);
    canvas.drawRRect(body, ink);

    // Head
    final head = RRect.fromRectAndRadius(
      const Rect.fromLTWH(21, 22, 38, 32),
      const Radius.circular(16),
    );
    canvas.drawRRect(head, fillSkin);
    canvas.drawRRect(head, ink);

    // Big goofy eyes
    canvas.drawCircle(const Offset(33, 36), 5.2, fillWhite);
    canvas.drawCircle(const Offset(47, 36), 5.2, fillWhite);
    canvas.drawCircle(const Offset(33, 36), 5.2, ink);
    canvas.drawCircle(const Offset(47, 36), 5.2, ink);

    if (connected) {
      canvas.drawCircle(const Offset(34, 36), 1.8, Paint()..color = DeckPalette.ink);
      canvas.drawCircle(const Offset(48, 36), 1.8, Paint()..color = DeckPalette.ink);
      // Cozy smile
      canvas.drawArc(
        const Rect.fromLTWH(34, 41, 12, 8),
        0.2,
        2.7,
        false,
        ink,
      );
    } else {
      // Sleepy half-lids
      canvas.drawLine(const Offset(28, 36), const Offset(38, 36), ink);
      canvas.drawLine(const Offset(42, 36), const Offset(52, 36), ink);
      canvas.drawCircle(const Offset(40, 46), 2.5, ink);
    }
  }

  @override
  bool shouldRepaint(covariant _MascotPainter oldDelegate) =>
      oldDelegate.connected != connected;
}

/// Custom hand-drawn cyberdeck watch logo for header & splash screen.
class NWatchLogo extends StatelessWidget {
  final double size;
  const NWatchLogo({super.key, this.size = 44});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _NWatchLogoPainter()),
    );
  }
}

class _NWatchLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 48.0;
    canvas.save();
    canvas.scale(s, s);

    final ink = Paint()
      ..color = DeckPalette.ink
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    // Watch straps (top & bottom)
    final strapPaint = Paint()..color = DeckPalette.sage;
    final topStrap = RRect.fromRectAndRadius(const Rect.fromLTWH(16, 2, 16, 9), const Radius.circular(3));
    final botStrap = RRect.fromRectAndRadius(const Rect.fromLTWH(16, 37, 16, 9), const Radius.circular(3));
    canvas.drawRRect(topStrap, strapPaint);
    canvas.drawRRect(topStrap, ink);
    canvas.drawRRect(botStrap, strapPaint);
    canvas.drawRRect(botStrap, ink);

    // Side buttons
    canvas.drawLine(const Offset(40, 18), const Offset(43, 18), ink);
    canvas.drawLine(const Offset(40, 30), const Offset(43, 30), ink);

    // Watch case
    final watchCase = RRect.fromRectAndRadius(const Rect.fromLTWH(8, 10, 32, 28), const Radius.circular(8));
    canvas.drawRRect(watchCase, Paint()..color = DeckPalette.ochre);
    canvas.drawRRect(watchCase, ink);

    // Inner OLED screen
    final screen = RRect.fromRectAndRadius(const Rect.fromLTWH(12, 14, 24, 20), const Radius.circular(4));
    canvas.drawRRect(screen, Paint()..color = DeckPalette.ink);

    // Crisp cyan "N" + pulse dot inside OLED
    final oledInk = Paint()
      ..color = DeckPalette.cyan
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final path = Path()
      ..moveTo(16, 29)
      ..lineTo(16, 19)
      ..lineTo(23, 29)
      ..lineTo(23, 19);
    canvas.drawPath(path, oledInk);
    canvas.drawCircle(const Offset(30, 21), 2.0, Paint()..color = DeckPalette.sage);
    canvas.drawLine(const Offset(27, 27), const Offset(32, 27), oledInk);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
