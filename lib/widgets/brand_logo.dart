import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';

/// ============================================================================
/// Melodian brand logo system
/// ----------------------------------------------------------------------------
/// Three pieces, all vector (no raster assets to bundle):
///   • [BrandMark]   — the "M" formed from two musical eighth-notes.
///   • [BrandLockup] — [BrandMark] + italic "Melodian" wordmark.
///   • [BrandLogo]   — the wordmark alone (kept for the many existing call
///                     sites; new code should prefer [BrandLockup]).
/// Vector rendering (CustomPainter + TextSpan) stays razor-sharp from a 24px
/// app-bar avatar to a full splash, on every platform.
/// ============================================================================

/// The wordmark "Melodian" as styled text. The leading "M" is brand orange; the
/// rest is [textColor]. An optional [mOutline] strokes the orange M so it stays
/// legible on same-colour backgrounds (e.g. the orange splash).
class BrandLogo extends StatelessWidget {
  const BrandLogo({
    super.key,
    this.fontSize = 22,
    this.textColor = AppColors.textDark,
    this.mOutline,
  });

  final double fontSize;
  final Color textColor;

  final Color? mOutline;

  List<Shadow> _outline(Color c) {
    const inner = 1.4;
    const outer = 2.6;
    final angles = <double>[
      -1.5708, -0.7854, 0, 0.7854, 1.5708, 2.3562, 3.14159, -2.3562,
      -0.3927, 0.3927, 1.1781, -1.1781,
    ];
    return [
      for (final a in angles)
        Shadow(color: c, offset: Offset(inner * math.cos(a), inner * math.sin(a)), blurRadius: 0),
      for (final a in angles)
        Shadow(color: c, offset: Offset(outer * math.cos(a), outer * math.sin(a)), blurRadius: 0.5),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        style: TextStyle(
          color: textColor,
          fontSize: fontSize,
          fontStyle: FontStyle.italic,
          fontWeight: FontWeight.w800,
          fontFamily: 'Inter',
        ),
        children: [
          TextSpan(
            text: 'M',
            style: TextStyle(
              color: AppColors.primary,
              shadows: mOutline != null ? _outline(mOutline!) : null,
            ),
          ),
          const TextSpan(text: 'elodian'),
        ],
      ),
    );
  }
}

/// The Melodian mark: an "M" built from two musical eighth-notes (melody +
/// dining). Crisp at any size via [CustomPainter]. On an orange surface pass
/// [monochrome] + [onColor] (e.g. white) so the charcoal note-heads don't
/// disappear.
class BrandMark extends StatelessWidget {
  const BrandMark({
    super.key,
    this.size = 96,
    this.monochrome = false,
    this.onColor,
  });

  final double size;
  final bool monochrome;
  final Color? onColor;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _BrandMarkPainter(monochrome: monochrome, onColor: onColor),
    );
  }
}

class _BrandMarkPainter extends CustomPainter {
  _BrandMarkPainter({required this.monochrome, this.onColor});

  final bool monochrome;
  final Color? onColor;

  Color get orange => monochrome ? (onColor ?? AppColors.primary) : AppColors.primary;
  Color get ink => monochrome ? (onColor ?? AppColors.textDark) : AppColors.textDark;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    canvas.save();

    final pad = s * 0.06;
    canvas.translate(pad, pad * 0.6);
    final w = s - pad * 2;

    final headRx = w * 0.135;
    final headRy = w * 0.092;
    final stemHalf = w * 0.028;
    final top = w * 0.10;
    final bottom = w * 0.78;
    final leftHead = Offset(w * 0.13, bottom);
    final rightHead = Offset(w * 0.87, bottom);
    final beamDip = w * 0.16;

    _drawStem(canvas, leftHead, stemHalf, top, leanRight: false);
    _drawStem(canvas, rightHead, stemHalf, top, leanRight: true);
    _drawBeams(canvas, leftHead, rightHead, top, beamDip, stemHalf);
    _drawHead(canvas, leftHead, headRx, headRy, tilt: -0.32);
    _drawHead(canvas, rightHead, headRx, headRy, tilt: 0.32);
    _drawAccentNote(canvas, w, bottom, top);

    canvas.restore();
  }

  void _drawStem(Canvas canvas, Offset base, double half, double top,
      {required bool leanRight}) {
    final lean = leanRight ? half * 0.6 : -half * 0.6;
    final path = Path()
      ..moveTo(base.dx - half, base.dy)
      ..lineTo(base.dx + half, base.dy)
      ..lineTo(base.dx + half + lean * 0.3, top + half)
      ..lineTo(base.dx - half + lean * 0.3, top + half)
      ..close();
    canvas.drawPath(path, Paint()..color = orange);
  }

  void _drawBeams(Canvas canvas, Offset left, Offset right, double top,
      double dip, double stemHalf) {
    final leftTop = Offset(left.dx, top);
    final rightTop = Offset(right.dx, top);
    final mid = Offset((left.dx + right.dx) / 2, top + dip);

    final outer = Path()
      ..moveTo(leftTop.dx - stemHalf, leftTop.dy)
      ..lineTo(leftTop.dx + stemHalf, leftTop.dy)
      ..quadraticBezierTo(mid.dx, mid.dy - stemHalf, rightTop.dx - stemHalf, rightTop.dy)
      ..lineTo(rightTop.dx + stemHalf, rightTop.dy)
      ..quadraticBezierTo(mid.dx, mid.dy + stemHalf, leftTop.dx + stemHalf, leftTop.dy)
      ..close();
    canvas.drawPath(outer, Paint()..color = orange);
  }

  void _drawHead(Canvas canvas, Offset c, double rx, double ry, {required double tilt}) {
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(tilt);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2),
      Paint()..color = ink,
    );
    canvas.restore();
  }

  void _drawAccentNote(Canvas canvas, double w, double bottom, double top) {
    final cx = w * 0.5;
    final cy = bottom - (bottom - top) * 0.42;
    final r = w * 0.034;
    final stemHalf = w * 0.013;
    final stemTop = top + (bottom - top) * 0.55;

    final stem = Path()
      ..moveTo(cx - stemHalf, cy)
      ..lineTo(cx + stemHalf, cy)
      ..lineTo(cx + stemHalf, stemTop)
      ..lineTo(cx - stemHalf, stemTop)
      ..close();
    canvas.drawPath(stem, Paint()..color = orange);

    canvas.drawCircle(Offset(cx, cy), r, Paint()..color = ink);
    canvas.drawCircle(
      Offset(cx, cy),
      r,
      Paint()..color = orange..style = PaintingStyle.stroke..strokeWidth = w * 0.012,
    );

    final flag = Path()
      ..moveTo(cx + stemHalf, stemTop)
      ..quadraticBezierTo(cx + w * 0.07, top + (bottom - top) * 0.5, cx + w * 0.085, top + (bottom - top) * 0.62)
      ..lineTo(cx + w * 0.085, top + (bottom - top) * 0.66)
      ..quadraticBezierTo(cx + w * 0.07, top + (bottom - top) * 0.58, cx + stemHalf, top + (bottom - top) * 0.61)
      ..close();
    canvas.drawPath(flag, Paint()..color = orange);
  }

  @override
  bool shouldRepaint(covariant _BrandMarkPainter old) =>
      old.monochrome != monochrome || old.onColor != onColor;
}

/// Full lockup: [BrandMark] + italic "Melodian" wordmark. Use on headers and
/// the splash where you want the whole brand, not just the glyph.
class BrandLockup extends StatelessWidget {
  const BrandLockup({
    super.key,
    this.markSize = 44,
    this.fontSize = 28,
    this.color = AppColors.textDark,
    this.accent = AppColors.primary,
    this.gap = 10,
    this.tagline = false,
  });

  final double markSize;
  final double fontSize;
  final Color color;
  final Color accent;
  final double gap;
  final bool tagline;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            BrandMark(size: markSize),
            SizedBox(width: gap),
            RichText(
              text: TextSpan(
                style: TextStyle(
                  color: color,
                  fontSize: fontSize,
                  fontStyle: FontStyle.italic,
                  fontWeight: FontWeight.w800,
                  fontFamily: 'Inter',
                  letterSpacing: 0.5,
                  height: 1.0,
                ),
                children: [
                  TextSpan(text: 'M', style: TextStyle(color: accent)),
                  const TextSpan(text: 'elodian'),
                ],
              ),
            ),
          ],
        ),
        if (tagline)
          Padding(
            padding: EdgeInsets.only(left: markSize + gap, top: 2),
            child: Text(
              'SCAN  ·  ORDER  ·  SAVOR',
              style: TextStyle(
                fontSize: fontSize * 0.27,
                letterSpacing: 4,
                fontWeight: FontWeight.w600,
                color: color.withValues(alpha: 0.55),
              ),
            ),
          ),
      ],
    );
  }
}
