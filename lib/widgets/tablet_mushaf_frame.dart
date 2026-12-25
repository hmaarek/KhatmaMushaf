import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/hizb_quarters_data.dart';
import '../theme/mushaf_theme.dart';
import '../utils/arabic_utils.dart';

/// Theme-aware heritage illumination palette modeled on authentic printed
/// Madinah/Ottoman Mushaf borders (emerald arabesque vine, antique gold
/// filigree, and delicate 5-petal rose blossoms).
class _MushafIlluminationPalette {
  final Color vineDark;
  final Color vineMid;
  final Color vineLightFill;
  final Color goldPrimary;
  final Color goldSoft;
  final Color blossomPetal;
  final Color blossomHighlight;
  final Color innerRule;
  final Color paperFill;

  const _MushafIlluminationPalette({
    required this.vineDark,
    required this.vineMid,
    required this.vineLightFill,
    required this.goldPrimary,
    required this.goldSoft,
    required this.blossomPetal,
    required this.blossomHighlight,
    required this.innerRule,
    required this.paperFill,
  });

  factory _MushafIlluminationPalette.fromTheme(MushafThemeData theme) {
    if (theme.isDark) {
      return _MushafIlluminationPalette(
        vineDark: const Color(0xFF1F4E3C),
        vineMid: const Color(0xFF347A5E),
        vineLightFill: const Color(0xFF152920),
        goldPrimary: const Color(0xFFD1AE62),
        goldSoft: const Color(0xFF8C723C),
        blossomPetal: const Color(0xFFB56077),
        blossomHighlight: const Color(0xFFE09FB0),
        innerRule: const Color(0xFF8C723C),
        paperFill: theme.pageBackground,
      );
    }
    if (theme.type == MushafThemeType.crispWhite) {
      return _MushafIlluminationPalette(
        vineDark: const Color(0xFF1F624C),
        vineMid: const Color(0xFF3A886C),
        vineLightFill: const Color(0xFFDDF0E8),
        goldPrimary: const Color(0xFFB48C42),
        goldSoft: const Color(0xFFD8BF8A),
        blossomPetal: const Color(0xFFC95A77),
        blossomHighlight: const Color(0xFFF2B6C5),
        innerRule: const Color(0xFF2B6E5E),
        paperFill: theme.pageBackground,
      );
    }
    // Warm Paper — authentic emerald-green, antique gold & rose-blossom Mushaf border
    return _MushafIlluminationPalette(
      vineDark: const Color(0xFF276247),
      vineMid: const Color(0xFF428866),
      vineLightFill: const Color(0xFFD5E6D6),
      goldPrimary: const Color(0xFFB0893E),
      goldSoft: const Color(0xFFD9C08B),
      blossomPetal: const Color(0xFFC85B77),
      blossomHighlight: const Color(0xFFF0B8C7),
      innerRule: const Color(0xFF336B50),
      paperFill: theme.pageBackground,
    );
  }
}

/// Paints a museum-grade illuminated botanical arabesque border around a tablet
/// or unfolded foldable Mushaf page:
/// - Scalloped pointed-arch outer silhouette
/// - Continuous emerald-green arabesque vine leaves
/// - Alternating 5-petal rose blossoms with golden centers
/// - Four ornate scalloped corner rosettes
/// - Crisp double inner rule enclosing the pure 15-line Quran text area
class OrnateMushafBorderPainter extends CustomPainter {
  final MushafThemeData theme;
  final double bandThickness;

  const OrnateMushafBorderPainter({
    required this.theme,
    required this.bandThickness,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final p = _MushafIlluminationPalette.fromTheme(theme);
    final double bt = bandThickness.clamp(14.0, 28.0);
    final fullRect = Offset.zero & size;

    // 1. Clean page background inside the border frame
    canvas.drawRect(fullRect, Paint()..color = p.paperFill);

    // Inner text box enclosed by the ornate band
    final innerRect = fullRect.deflate(bt);

    // 2. Draw repeating scalloped arabesque + blossom motif along all 4 edges
    //    (starting slightly inside the corner rosettes so junctions are 100% seamless
    //     and keeping the outer silhouette purely scalloped against the paper!)
    final double cornerSpan = bt * 0.90;
    _drawOrnamentalEdge(
      canvas,
      p,
      start: Offset(cornerSpan, bt * 0.5),
      end: Offset(size.width - cornerSpan, bt * 0.5),
      bandWidth: bt,
      outwardNormal: const Offset(0, -1),
    );
    _drawOrnamentalEdge(
      canvas,
      p,
      start: Offset(size.width - cornerSpan, size.height - bt * 0.5),
      end: Offset(cornerSpan, size.height - bt * 0.5),
      bandWidth: bt,
      outwardNormal: const Offset(0, 1),
    );
    _drawOrnamentalEdge(
      canvas,
      p,
      start: Offset(size.width - bt * 0.5, cornerSpan),
      end: Offset(size.width - bt * 0.5, size.height - cornerSpan),
      bandWidth: bt,
      outwardNormal: const Offset(1, 0),
    );
    _drawOrnamentalEdge(
      canvas,
      p,
      start: Offset(bt * 0.5, size.height - cornerSpan),
      end: Offset(bt * 0.5, cornerSpan),
      bandWidth: bt,
      outwardNormal: const Offset(-1, 0),
    );

    // 3. Four ornate corner medallions overlapping cleanly over horizontal & vertical edges
    final cornerCenters = <Offset>[
      Offset(bt * 0.54, bt * 0.54),
      Offset(size.width - bt * 0.54, bt * 0.54),
      Offset(bt * 0.54, size.height - bt * 0.54),
      Offset(size.width - bt * 0.54, size.height - bt * 0.54),
    ];
    for (final c in cornerCenters) {
      _drawCornerRosette(canvas, p, c, bt * 0.56);
    }

    // 4. Crisp triple inner framing rules enclosing the Quran text field
    final innerOuterRule = Paint()
      ..color = p.vineDark
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.45;
    final innerGoldRule = Paint()
      ..color = p.goldPrimary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    final innerHairRule = Paint()
      ..color = p.innerRule.withValues(alpha: 0.72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85;

    canvas.drawRect(innerRect, innerOuterRule);
    canvas.drawRect(innerRect.deflate(2.2), innerGoldRule);
    canvas.drawRect(innerRect.deflate(4.0), innerHairRule);
  }

  void _drawOrnamentalEdge(
    Canvas canvas,
    _MushafIlluminationPalette p, {
    required Offset start,
    required Offset end,
    required double bandWidth,
    required Offset outwardNormal,
  }) {
    final dx = end.dx - start.dx;
    final dy = end.dy - start.dy;
    final length = math.sqrt(dx * dx + dy * dy);
    if (length < bandWidth) return;

    final angle = math.atan2(dy, dx);
    // Desired module width: ~1.85x band thickness for balanced botanical rhythm
    final double approxUnit = bandWidth * 1.85;
    final int count = math.max(3, (length / approxUnit).round());
    final double unitLen = length / count;
    final double halfB = bandWidth * 0.44;

    canvas.save();
    canvas.translate(start.dx, start.dy);
    canvas.rotate(angle);

    // Determine whether +Y or -Y points outward in local coordinates
    // Local tangent is (+1, 0), rotated by angle.
    // Check dot product of local (0, -1) rotated by angle with outwardNormal:
    final localNegY = Offset(math.sin(angle), -math.cos(angle));
    final double outSign =
        (localNegY.dx * outwardNormal.dx + localNegY.dy * outwardNormal.dy) >= 0
        ? -1.0
        : 1.0;

    final darkVineFill = Paint()
      ..color = p.vineDark
      ..style = PaintingStyle.fill;
    final midVineFill = Paint()
      ..color = p.vineMid
      ..style = PaintingStyle.fill;
    final goldStroke = Paint()
      ..color = p.goldPrimary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85;
    final darkStroke = Paint()
      ..color = p.vineDark
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    final creamHighlight = Paint()
      ..color = p.paperFill.withValues(alpha: theme.isDark ? 0.45 : 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.75;

    for (int i = 0; i < count; i++) {
      final double x0 = i * unitLen;
      final double xm = x0 + unitLen * 0.5;
      final double x1 = x0 + unitLen;

      // A. Scalloped outer pointed arch crest (filling seamlessly down to inner rule)
      final crestPath = Path()
        ..moveTo(x0, outSign * halfB * 0.52)
        ..quadraticBezierTo(
          x0 + unitLen * 0.24,
          outSign * halfB * 1.02,
          xm,
          outSign * halfB * 1.18,
        )
        ..quadraticBezierTo(
          x1 - unitLen * 0.24,
          outSign * halfB * 1.02,
          x1,
          outSign * halfB * 0.52,
        )
        ..lineTo(x1, -outSign * bandWidth * 0.50)
        ..lineTo(x0, -outSign * bandWidth * 0.50)
        ..close();

      canvas.drawPath(
        crestPath,
        Paint()
          ..color = p.vineLightFill
          ..style = PaintingStyle.fill,
      );

      // B. Undulating emerald vine leaves arching left and right from the center blossom
      final leftLeaf = Path()
        ..moveTo(x0 + unitLen * 0.04, -outSign * halfB * 0.42)
        ..quadraticBezierTo(
          x0 + unitLen * 0.18,
          outSign * halfB * 0.78,
          xm - unitLen * 0.11,
          outSign * halfB * 0.34,
        )
        ..quadraticBezierTo(
          x0 + unitLen * 0.24,
          -outSign * halfB * 0.52,
          x0 + unitLen * 0.04,
          -outSign * halfB * 0.42,
        )
        ..close();

      final rightLeaf = Path()
        ..moveTo(x1 - unitLen * 0.04, -outSign * halfB * 0.42)
        ..quadraticBezierTo(
          x1 - unitLen * 0.18,
          outSign * halfB * 0.78,
          xm + unitLen * 0.11,
          outSign * halfB * 0.34,
        )
        ..quadraticBezierTo(
          x1 - unitLen * 0.24,
          -outSign * halfB * 0.52,
          x1 - unitLen * 0.04,
          -outSign * halfB * 0.42,
        )
        ..close();

      canvas.drawPath(leftLeaf, midVineFill);
      canvas.drawPath(rightLeaf, midVineFill);
      canvas.drawPath(leftLeaf, darkStroke);
      canvas.drawPath(rightLeaf, darkStroke);

      // C. Inner darker emerald sepal cradling the flower base
      final sepalPath = Path()
        ..moveTo(x0 + unitLen * 0.18, -outSign * halfB * 0.72)
        ..quadraticBezierTo(
          xm,
          -outSign * halfB * 0.08,
          x1 - unitLen * 0.18,
          -outSign * halfB * 0.72,
        )
        ..quadraticBezierTo(
          xm,
          -outSign * halfB * 0.90,
          x0 + unitLen * 0.18,
          -outSign * halfB * 0.72,
        )
        ..close();
      canvas.drawPath(sepalPath, darkVineFill);

      // D. Fine scalloped outer contour & inner gold vine curl
      final outerEdge = Path()
        ..moveTo(x0, outSign * halfB * 0.52)
        ..quadraticBezierTo(
          x0 + unitLen * 0.24,
          outSign * halfB * 1.02,
          xm,
          outSign * halfB * 1.18,
        )
        ..quadraticBezierTo(
          x1 - unitLen * 0.24,
          outSign * halfB * 1.02,
          x1,
          outSign * halfB * 0.52,
        );
      canvas.drawPath(outerEdge, darkStroke);
      canvas.drawPath(
        outerEdge.shift(Offset(0, -outSign * 1.6)),
        creamHighlight,
      );

      // E. Delicate 5-petal rose blossom at the center of each arch unit
      _drawFivePetalBlossom(
        canvas,
        p,
        center: Offset(xm, outSign * halfB * 0.04),
        radius: (bandWidth * 0.26).clamp(3.8, 6.8),
      );

      // F. Golden berry dot at the junction between adjacent arches
      if (i > 0) {
        final jPt = Offset(x0, outSign * halfB * 0.18);
        canvas.drawCircle(
          jPt,
          (bandWidth * 0.095).clamp(1.4, 2.4),
          Paint()..color = p.goldPrimary,
        );
        canvas.drawCircle(
          Offset(x0, outSign * halfB * 0.55),
          (bandWidth * 0.06).clamp(1.0, 1.6),
          Paint()..color = p.vineDark,
        );
      }
      // Subtle gold filigree arc beneath blossom
      canvas.drawArc(
        Rect.fromCenter(
          center: Offset(xm, outSign * halfB * 0.04),
          width: bandWidth * 0.66,
          height: bandWidth * 0.56,
        ),
        0,
        math.pi * 2,
        false,
        goldStroke..color = p.goldPrimary.withValues(alpha: 0.35),
      );
    }

    canvas.restore();
  }

  void _drawFivePetalBlossom(
    Canvas canvas,
    _MushafIlluminationPalette p, {
    required Offset center,
    required double radius,
  }) {
    final petalFill = Paint()
      ..color = p.blossomPetal
      ..style = PaintingStyle.fill;
    final petalHi = Paint()
      ..color = p.blossomHighlight.withValues(alpha: 0.75)
      ..style = PaintingStyle.fill;
    final petalStroke = Paint()
      ..color = p.vineDark.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.45;

    for (int k = 0; k < 5; k++) {
      final a = -math.pi / 2 + (k * 2.0 * math.pi / 5.0);
      final pCenter = Offset(
        center.dx + radius * 0.52 * math.cos(a),
        center.dy + radius * 0.52 * math.sin(a),
      );
      canvas.drawCircle(pCenter, radius * 0.44, petalFill);
      canvas.drawCircle(
        Offset(
          center.dx + radius * 0.40 * math.cos(a),
          center.dy + radius * 0.40 * math.sin(a),
        ),
        radius * 0.22,
        petalHi,
      );
      canvas.drawCircle(pCenter, radius * 0.44, petalStroke);
    }

    // Golden blossom heart
    canvas.drawCircle(center, radius * 0.28, Paint()..color = p.goldPrimary);
    canvas.drawCircle(
      center,
      radius * 0.13,
      Paint()..color = p.paperFill.withValues(alpha: 0.9),
    );
  }

  void _drawCornerRosette(
    Canvas canvas,
    _MushafIlluminationPalette p,
    Offset center,
    double radius,
  ) {
    // Scalloped 8-lobed emerald medallion
    final path = Path();
    const lobes = 8;
    for (int i = 0; i < lobes; i++) {
      final a0 = (i * 2.0 * math.pi) / lobes;
      final aMid = ((i + 0.5) * 2.0 * math.pi) / lobes;
      final a1 = ((i + 1.0) * 2.0 * math.pi) / lobes;
      final rIn = radius * 0.78;
      final rOut = radius * 1.12;
      final p0 = Offset(
        center.dx + rIn * math.cos(a0),
        center.dy + rIn * math.sin(a0),
      );
      final pC = Offset(
        center.dx + rOut * math.cos(aMid),
        center.dy + rOut * math.sin(aMid),
      );
      final p1 = Offset(
        center.dx + rIn * math.cos(a1),
        center.dy + rIn * math.sin(a1),
      );
      if (i == 0) path.moveTo(p0.dx, p0.dy);
      path.quadraticBezierTo(pC.dx, pC.dy, p1.dx, p1.dy);
    }
    path.close();

    canvas.drawPath(path, Paint()..color = p.vineDark);
    canvas.drawPath(
      path,
      Paint()
        ..color = p.goldPrimary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
    canvas.drawCircle(center, radius * 0.68, Paint()..color = p.vineLightFill);
    _drawFivePetalBlossom(canvas, p, center: center, radius: radius * 0.54);
  }

  @override
  bool shouldRepaint(covariant OrnateMushafBorderPainter oldDelegate) {
    return oldDelegate.theme.type != theme.type ||
        oldDelegate.bandThickness != bandThickness;
  }
}

/// Authentic outer-margin Juz, Half-Juz, and Quarter/Half/Three-Quarters Hizb
/// illuminated Shamsah medallion positioned outside the decorative Mushaf frame
/// at the exact vertical line where the division begins.
class MarginJuzShamsahWidget extends StatelessWidget {
  final int juzNumber;
  final int hizbNumber;
  final MushafDivisionKind kind;
  final MushafThemeData theme;
  final double width;
  final double height;

  const MarginJuzShamsahWidget({
    super.key,
    required this.juzNumber,
    required this.hizbNumber,
    this.kind = MushafDivisionKind.juzStart,
    required this.theme,
    this.width = 46.0,
    this.height = 114.0,
  });

  @override
  Widget build(BuildContext context) {
    final p = _MushafIlluminationPalette.fromTheme(theme);
    final juzDigits = ArabicUtils.toArabicDigits(juzNumber);
    final hizbDigits = ArabicUtils.toArabicDigits(hizbNumber);
    final double fontSize = (width * 0.215).clamp(8.2, 11.5);

    final (String topLine, String bottomLine) = switch (kind) {
      MushafDivisionKind.juzStart => ('الجزء $juzDigits', 'الحزب $hizbDigits'),
      MushafDivisionKind.halfJuz => ('الحزب $hizbDigits', 'نصف الجزء'),
      MushafDivisionKind.quarterHizb => ('ربع', 'الحزب $hizbDigits'),
      MushafDivisionKind.halfHizb => ('نصف', 'الحزب $hizbDigits'),
      MushafDivisionKind.threeQuartersHizb => (
        'ثلاثة أرباع',
        'الحزب $hizbDigits',
      ),
    };

    final bool isMajor =
        kind == MushafDivisionKind.juzStart ||
        kind == MushafDivisionKind.halfJuz;

    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: _MarginJuzShamsahPainter(
          palette: p,
          isDark: theme.isDark,
          kind: kind,
        ),
        child: Center(
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: width * 0.13,
              vertical: height * (isMajor ? 0.24 : 0.20),
            ),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      topLine,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: theme.glyphColor,
                        fontSize: kind == MushafDivisionKind.threeQuartersHizb
                            ? fontSize * 0.88
                            : fontSize,
                        fontWeight: FontWeight.w800,
                        height: 1.15,
                      ),
                    ),
                    Container(
                      margin: const EdgeInsets.symmetric(vertical: 2.0),
                      width: width * 0.42,
                      height: 0.9,
                      color: p.goldPrimary.withValues(alpha: 0.75),
                    ),
                    Text(
                      bottomLine,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: theme.isDark ? p.goldPrimary : p.vineDark,
                        fontSize: fontSize * 0.92,
                        fontWeight: FontWeight.w800,
                        height: 1.15,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MarginJuzShamsahPainter extends CustomPainter {
  final _MushafIlluminationPalette palette;
  final bool isDark;
  final MushafDivisionKind kind;

  const _MarginJuzShamsahPainter({
    required this.palette,
    required this.isDark,
    this.kind = MushafDivisionKind.juzStart,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final p = palette;
    final cx = size.width / 2.0;
    final cy = size.height / 2.0;
    final bool isJuz = kind == MushafDivisionKind.juzStart;
    final bool isHalfJuz = kind == MushafDivisionKind.halfJuz;
    final bool isMajor = isJuz || isHalfJuz;

    final rx = size.width * (isMajor ? 0.43 : 0.41);
    final ry = size.height * (isMajor ? 0.34 : 0.36);

    // 1. Top and bottom slender golden/emerald spire finials
    final spirePaint = Paint()
      ..color = isMajor ? p.vineDark : p.goldPrimary
      ..style = PaintingStyle.stroke
      ..strokeWidth = isMajor ? 1.05 : 0.9;
    final goldDot = Paint()..color = p.goldPrimary;

    // Top spire
    canvas.drawLine(
      Offset(cx, size.height * (isMajor ? 0.02 : 0.04)),
      Offset(cx, cy - ry * 1.14),
      spirePaint,
    );
    if (isMajor) {
      _drawTeardropCrown(
        canvas,
        p,
        tip: Offset(cx, size.height * 0.055),
        baseY: cy - ry * 1.06,
        halfWidth: rx * (isJuz ? 0.34 : 0.28),
      );
    } else {
      _drawDiamondBud(canvas, p, Offset(cx, size.height * 0.095), rx * 0.20);
    }
    canvas.drawCircle(
      Offset(cx, size.height * (isMajor ? 0.03 : 0.05)),
      isMajor ? 1.6 : 1.3,
      goldDot,
    );

    // Bottom spire
    canvas.drawLine(
      Offset(cx, cy + ry * 1.14),
      Offset(cx, size.height * (isMajor ? 0.98 : 0.96)),
      spirePaint,
    );
    if (isMajor) {
      _drawTeardropCrown(
        canvas,
        p,
        tip: Offset(cx, size.height * 0.945),
        baseY: cy + ry * 1.06,
        halfWidth: rx * (isJuz ? 0.34 : 0.28),
      );
    } else {
      _drawDiamondBud(canvas, p, Offset(cx, size.height * 0.905), rx * 0.20);
    }
    canvas.drawCircle(
      Offset(cx, size.height * (isMajor ? 0.97 : 0.95)),
      isMajor ? 1.6 : 1.3,
      goldDot,
    );

    // 2. Scalloped pointed-oval outer Shamsah body
    final outerPath = Path();
    final int steps = isMajor ? 16 : 12;
    for (int i = 0; i < steps; i++) {
      final a0 = (i * 2.0 * math.pi) / steps;
      final aMid = ((i + 0.5) * 2.0 * math.pi) / steps;
      final a1 = ((i + 1.0) * 2.0 * math.pi) / steps;

      Offset ptAt(double a, double scale) {
        final cosA = math.cos(a);
        final sinA = math.sin(a);
        final pinch = 1.0 - 0.14 * (sinA * sinA);
        return Offset(
          cx + rx * scale * pinch * cosA,
          cy + ry * scale * 1.14 * sinA,
        );
      }

      final p0 = ptAt(a0, 0.92);
      final pC = ptAt(aMid, isMajor ? 1.08 : 1.05);
      final p1 = ptAt(a1, 0.92);
      if (i == 0) outerPath.moveTo(p0.dx, p0.dy);
      outerPath.quadraticBezierTo(pC.dx, pC.dy, p1.dx, p1.dy);
    }
    outerPath.close();

    // Distinct authentic color weight:
    // Juz Start = rich deep emerald; Half Juz = medium emerald; Hizb Quarters = delicate sage-gold
    final Color shellFill = isJuz
        ? p.vineDark
        : isHalfJuz
        ? p.vineMid
        : p.vineLightFill;
    final Color shellStroke = isMajor ? p.goldPrimary : p.vineDark;

    canvas.drawPath(outerPath, Paint()..color = shellFill);
    canvas.drawPath(
      outerPath,
      Paint()
        ..color = shellStroke
        ..style = PaintingStyle.stroke
        ..strokeWidth = isMajor ? 1.1 : 1.0,
    );

    // 3. Soft sage botanical inner ring
    final midRect = Rect.fromCenter(
      center: Offset(cx, cy),
      width: rx * 1.68,
      height: ry * 1.96,
    );
    canvas.drawOval(
      midRect,
      Paint()..color = isMajor ? p.vineLightFill : p.goldSoft.withValues(alpha: 0.28),
    );
    canvas.drawOval(
      midRect,
      Paint()
        ..color = isMajor ? p.vineMid : p.goldPrimary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.85,
    );

    // 4. Delicate 5-petal rose blossoms on Juz/Half-Juz poles, or golden buds on Hizb quarters
    if (isMajor) {
      final blossomR = (size.width * (isJuz ? 0.095 : 0.078)).clamp(2.8, 4.8);
      for (final pt in <Offset>[
        Offset(cx, cy - ry * 0.86),
        Offset(cx, cy + ry * 0.86),
      ]) {
        for (int k = 0; k < 5; k++) {
          final a = -math.pi / 2 + (k * 2.0 * math.pi / 5.0);
          canvas.drawCircle(
            Offset(
              pt.dx + blossomR * 0.48 * math.cos(a),
              pt.dy + blossomR * 0.48 * math.sin(a),
            ),
            blossomR * 0.42,
            Paint()..color = p.blossomPetal,
          );
        }
        canvas.drawCircle(pt, blossomR * 0.30, goldDot);
      }
    } else {
      for (final pt in <Offset>[
        Offset(cx, cy - ry * 0.84),
        Offset(cx, cy + ry * 0.84),
      ]) {
        canvas.drawCircle(pt, (size.width * 0.055).clamp(1.8, 2.8), Paint()..color = p.blossomPetal);
        canvas.drawCircle(pt, (size.width * 0.025).clamp(0.9, 1.4), goldDot);
      }
    }
    for (final sign in const [-1.0, 1.0]) {
      canvas.drawCircle(
        Offset(cx + sign * rx * 0.83, cy),
        (size.width * 0.042).clamp(1.4, 2.2),
        goldDot,
      );
    }

    // 5. Crisp inner parchment cartouche holding the Arabic division label cleanly
    final textCartouche = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx, cy),
        width: rx * 1.42,
        height: ry * (isMajor ? 1.34 : 1.40),
      ),
      Radius.circular(rx * 0.52),
    );
    canvas.drawRRect(textCartouche, Paint()..color = p.paperFill);
    canvas.drawRRect(
      textCartouche,
      Paint()
        ..color = p.goldPrimary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
  }

  void _drawDiamondBud(
    Canvas canvas,
    _MushafIlluminationPalette p,
    Offset center,
    double r,
  ) {
    final path = Path()
      ..moveTo(center.dx, center.dy - r * 1.35)
      ..lineTo(center.dx + r * 0.85, center.dy)
      ..lineTo(center.dx, center.dy + r * 1.35)
      ..lineTo(center.dx - r * 0.85, center.dy)
      ..close();
    canvas.drawPath(path, Paint()..color = p.vineMid);
    canvas.drawPath(
      path,
      Paint()
        ..color = p.goldPrimary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.75,
    );
  }

  void _drawTeardropCrown(
    Canvas canvas,
    _MushafIlluminationPalette p, {
    required Offset tip,
    required double baseY,
    required double halfWidth,
  }) {
    final midY = (tip.dy + baseY) * 0.5;
    final crown = Path()
      ..moveTo(tip.dx, tip.dy)
      ..quadraticBezierTo(tip.dx + halfWidth, midY, tip.dx, baseY)
      ..quadraticBezierTo(tip.dx - halfWidth, midY, tip.dx, tip.dy)
      ..close();
    canvas.drawPath(crown, Paint()..color = p.vineMid);
    canvas.drawPath(
      crown,
      Paint()
        ..color = p.goldPrimary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.85,
    );
    canvas.drawCircle(
      Offset(tip.dx, midY),
      halfWidth * 0.28,
      Paint()..color = p.blossomPetal,
    );
  }

  @override
  bool shouldRepaint(covariant _MarginJuzShamsahPainter oldDelegate) {
    return oldDelegate.isDark != isDark ||
        oldDelegate.kind != kind ||
        oldDelegate.palette.vineDark != palette.vineDark;
  }
}

/// Realistic central book spine gutter rendered between the right (odd) and
/// left (even) facing pages of a two-page open Mushaf spread.
class MushafBookSpineGutter extends StatelessWidget {
  final double width;
  final MushafThemeData theme;

  const MushafBookSpineGutter({
    super.key,
    required this.width,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    final List<Color> gradientColors = theme.isDark
        ? [
            theme.pageBackground,
            const Color(0xFF141009),
            const Color(0xFF211A0E),
            const Color(0xFF141009),
            theme.pageBackground,
          ]
        : [
            theme.pageBackground,
            const Color(0xFF4A381D).withValues(alpha: 0.12),
            const Color(0xFF4A381D).withValues(alpha: 0.24),
            const Color(0xFF4A381D).withValues(alpha: 0.12),
            theme.pageBackground,
          ];
    final Color crease = theme.isDark
        ? theme.ornamentSecondary.withValues(alpha: 0.24)
        : const Color(0xFF8C734B).withValues(alpha: 0.38);

    return IgnorePointer(
      child: Container(
        width: width,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: gradientColors,
            stops: const [0.0, 0.30, 0.50, 0.70, 1.0],
          ),
        ),
        child: Center(
          child: Container(width: 1.0, color: crease),
        ),
      ),
    );
  }
}
