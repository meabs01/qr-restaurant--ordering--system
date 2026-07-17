import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';

/// Classic QR-scanning overlay: a darkened scrim with a centered square
/// cutout, four animated corner brackets, and a horizontal scan line that
/// sweeps top↔bottom on an infinite loop. Stack it above any camera view.
class QrScanOverlay extends StatefulWidget {
  const QrScanOverlay({
    super.key,
    this.cutoutFraction = 0.66,
    this.accent = Colors.white,
    this.lineColor = AppColors.primary,
  });

  /// How much of the smaller screen dimension the square cutout occupies.
  final double cutoutFraction;
  final Color accent;
  final Color lineColor;

  @override
  State<QrScanOverlay> createState() => _QrScanOverlayState();
}

class _QrScanOverlayState extends State<QrScanOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _sweep;
  late final AnimationController _pulse;
  late final Animation<double> _pulseCurve;

  @override
  void initState() {
    super.initState();
    _sweep = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
    _pulseCurve = CurvedAnimation(parent: _pulse, curve: Curves.easeInOut);
  }

  @override
  void dispose() {
    _sweep.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final cutout = size.shortestSide * widget.cutoutFraction;
        final left = (size.width - cutout) / 2;
        final top = (size.height - cutout) / 2;
        final rect = Rect.fromLTWH(left, top, cutout, cutout);

        return IgnorePointer(
          child: Stack(
            children: [
              // Scrim with a square hole.
              CustomPaint(
                size: size,
                painter: _ScrimPainter(rect: rect, color: Colors.black54),
              ),
              // Animated corner brackets.
              Positioned(
                left: rect.left,
                top: rect.top,
                child: AnimatedBuilder(
                  animation: _pulseCurve,
                  builder: (context, _) {
                    return _Brackets(
                      size: cutout,
                      color: widget.accent,
                      alphaScale: 0.6 + 0.4 * _pulseCurve.value,
                    );
                  },
                ),
              ),
              // Sweeping scan line.
              Positioned(
                left: rect.left + 8,
                top: rect.top,
                width: cutout - 16,
                height: cutout,
                child: ClipRect(
                  child: AnimatedBuilder(
                    animation: _sweep,
                    builder: (context, child) {
                      return Transform.translate(
                        offset: Offset(0, _sweep.value * (cutout - 4)),
                        child: child,
                      );
                    },
                    child: _ScanLine(color: widget.lineColor),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ScrimPainter extends CustomPainter {
  _ScrimPainter({required this.rect, required this.color});
  final Rect rect;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final outer = Path()..addRect(Offset.zero & size);
    final hole = Path()..addRRect(RRect.fromRectAndRadius(
        rect, const Radius.circular(16)));
    canvas.drawPath(Path.combine(PathOperation.difference, outer, hole), paint);
  }

  @override
  bool shouldRepaint(covariant _ScrimPainter oldDelegate) =>
      rect != oldDelegate.rect || color != oldDelegate.color;
}

class _Brackets extends StatelessWidget {
  const _Brackets({
    required this.size,
    required this.color,
    required this.alphaScale,
  });

  final double size;
  final Color color;
  final double alphaScale;

  @override
  Widget build(BuildContext context) {
    final arm = size * 0.18;
    final sw = 4.0;
    final c = color.withValues(alpha: color.a * alphaScale);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        children: [
          // top-left
          Positioned(
            left: 0,
            top: 0,
            child: Row(
              children: [
                Container(width: sw, height: arm, color: c),
                Container(width: arm, height: sw, color: c),
              ],
            ),
          ),
          // top-right
          Positioned(
            right: 0,
            top: 0,
            child: Row(
              children: [
                Container(width: arm, height: sw, color: c),
                Container(width: sw, height: arm, color: c),
              ],
            ),
          ),
          // bottom-left
          Positioned(
            left: 0,
            bottom: 0,
            child: Column(
              children: [
                Container(width: sw, height: arm, color: c),
                Container(width: arm, height: sw, color: c),
              ],
            ),
          ),
          // bottom-right
          Positioned(
            right: 0,
            bottom: 0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(width: arm, height: sw, color: c),
                Container(width: sw, height: arm, color: c),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ScanLine extends StatelessWidget {
  const _ScanLine({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          height: 2,
          decoration: BoxDecoration(
            color: color,
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.6),
                blurRadius: 12,
                spreadRadius: 2,
              ),
            ],
          ),
        ),
      ],
    );
  }
}