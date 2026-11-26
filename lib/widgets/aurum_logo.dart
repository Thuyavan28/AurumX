import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../utils/app_colors.dart';

/// Minted gold bullion coin monogram with reeded outer rim and precision X.
class AurumLogo extends StatelessWidget {
  const AurumLogo({
    super.key,
    this.size = 96,
    this.glow = true,
    this.progress = 1,
    this.ringColor,
    this.metalColor,
  });

  final double size;
  final bool glow;

  /// 0..1 draw-on progress for the splash sequence.
  final double progress;
  final Color? ringColor;
  final Color? metalColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _AurumLogoPainter(
          progress: progress,
          glow: glow,
          ringColor: ringColor ?? AppColors.gold,
          metalColor: metalColor ?? AppColors.brightGold,
        ),
      ),
    );
  }
}

class _AurumLogoPainter extends CustomPainter {
  _AurumLogoPainter({
    required this.progress,
    required this.glow,
    required this.ringColor,
    required this.metalColor,
  });

  final double progress;
  final bool glow;
  final Color ringColor;
  final Color metalColor;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = Offset(size.width / 2, size.height / 2);
    final unit = size.shortestSide;
    final outerRadius = unit * 0.44;
    final ringRadius = unit * 0.39;
    final ringWidth = unit * 0.036;

    final ringProgress = (progress / 0.55).clamp(0.0, 1.0);
    final xProgress = ((progress - 0.35) / 0.5).clamp(0.0, 1.0);
    final accentProgress = ((progress - 0.75) / 0.25).clamp(0.0, 1.0);

    // Subtle solid gold halo behind coin.
    if (glow && ringProgress > 0.1) {
      canvas.drawCircle(
        centre,
        outerRadius * 1.08,
        Paint()..color = ringColor.withValues(alpha: 0.08 * ringProgress),
      );
    }

    // Minted outer reeded coin teeth (72 precision ticks).
    if (ringProgress > 0) {
      const totalTicks = 72;
      final visibleTicks = (totalTicks * ringProgress).round();
      final tickPaint = Paint()
        ..strokeWidth = math.max(1.2, unit * 0.012)
        ..strokeCap = StrokeCap.round;

      for (var i = 0; i < visibleTicks; i++) {
        final angle = -math.pi / 2 + (i / totalTicks) * math.pi * 2;
        final isMajor = i % 6 == 0;
        tickPaint.color = isMajor
            ? metalColor.withValues(alpha: 0.9)
            : ringColor.withValues(alpha: 0.45);
        final r1 = outerRadius - (isMajor ? unit * 0.032 : unit * 0.018);
        final r2 = outerRadius;
        canvas.drawLine(
          centre + Offset(math.cos(angle) * r1, math.sin(angle) * r1),
          centre + Offset(math.cos(angle) * r2, math.sin(angle) * r2),
          tickPaint,
        );
      }

      // Coin face backing & solid chamfered gold ring.
      canvas.drawCircle(
        centre,
        ringRadius,
        Paint()..color = const Color(0xFF12100A),
      );

      final ringRect = Rect.fromCircle(center: centre, radius: ringRadius);
      canvas.drawArc(
        ringRect,
        -math.pi / 2,
        math.pi * 2 * ringProgress,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = ringWidth
          ..strokeCap = StrokeCap.round
          ..color = ringColor,
      );

      // Inner precision hairline ring.
      if (ringProgress > 0.75) {
        final inner = ((ringProgress - 0.75) / 0.25).clamp(0.0, 1.0);
        canvas.drawCircle(
          centre,
          ringRadius * 0.85,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.0, unit * 0.008)
            ..color = metalColor.withValues(alpha: 0.4 * inner),
        );
      }
    }

    // --- Sculpted X monogram with solid shadow & gold bevel ----------------
    if (xProgress > 0) {
      final barLength = unit * 0.46;
      final barWidth = unit * 0.092;
      final gap = barWidth * 0.4;

      Path rotatedBar(double angle, double width, double height) {
        final path = Path()
          ..addRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset.zero,
                width: width,
                height: height,
              ),
              Radius.circular(barWidth * 0.42),
            ),
          );
        return path.transform(
          (Matrix4.identity()..rotateZ(angle)).storage,
        );
      }

      final barA = rotatedBar(math.pi / 4, barLength * xProgress, barWidth);
      final barB = rotatedBar(-math.pi / 4, barLength * xProgress, barWidth);
      final gapBar = rotatedBar(
        -math.pi / 4,
        barLength * xProgress,
        barWidth + gap * 2,
      );

      var xPath = Path.combine(PathOperation.difference, barA, gapBar);
      xPath = Path.combine(PathOperation.union, xPath, barB);
      xPath = xPath.transform(
        Matrix4.translationValues(centre.dx, centre.dy, 0).storage,
      );

      // Engraved drop shadow.
      canvas.drawPath(
        xPath.shift(Offset(0, unit * 0.018)),
        Paint()..color = AppColors.darkGold.withValues(alpha: 0.6),
      );

      // Solid gold monogram fill.
      canvas.drawPath(
        xPath,
        Paint()
          ..style = PaintingStyle.fill
          ..color = ringColor,
      );

      // Crisp specular highlight clipped to upper edge.
      final bounds = xPath.getBounds();
      canvas.save();
      canvas.clipPath(xPath);
      canvas.drawRect(
        Rect.fromLTWH(
          bounds.left,
          bounds.top,
          bounds.width,
          bounds.height * 0.36,
        ),
        Paint()..color = metalColor.withValues(alpha: 0.55),
      );
      canvas.restore();
    }

    // --- Silver assay satellite -------------------------------------------
    if (accentProgress > 0) {
      final angle = -math.pi * 0.22;
      final dotCentre = centre +
          Offset(
            math.cos(angle) * ringRadius,
            math.sin(angle) * ringRadius,
          );
      final dotRadius = unit * 0.024 * accentProgress;
      canvas.drawCircle(
        dotCentre,
        dotRadius,
        Paint()..color = AppColors.brightSilver,
      );
      canvas.drawCircle(
        dotCentre,
        dotRadius * 0.45,
        Paint()..color = Colors.white,
      );
    }
  }

  @override
  bool shouldRepaint(_AurumLogoPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.glow != glow ||
      oldDelegate.ringColor != ringColor ||
      oldDelegate.metalColor != metalColor;
}

/// Solid yellow-gold wordmark with optional crisp metallic glint pulse.
class MetallicText extends StatefulWidget {
  const MetallicText(
    this.text, {
    super.key,
    this.style,
    this.shimmer = false,
    this.textAlign = TextAlign.center,
  });

  final String text;
  final TextStyle? style;
  final bool shimmer;
  final TextAlign textAlign;

  @override
  State<MetallicText> createState() => _MetallicTextState();
}

class _MetallicTextState extends State<MetallicText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    if (widget.shimmer) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant MetallicText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.shimmer && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.shimmer && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = widget.style ??
        const TextStyle(
          fontFamily: 'Cinzel',
          fontSize: 40,
          fontWeight: FontWeight.w700,
          letterSpacing: 6,
        );

    if (!widget.shimmer) {
      return Text(
        widget.text,
        textAlign: widget.textAlign,
        style: base.copyWith(color: AppColors.gold),
      );
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final color = Color.lerp(
          AppColors.gold,
          AppColors.brightGold,
          _controller.value,
        );
        return Text(
          widget.text,
          textAlign: widget.textAlign,
          style: base.copyWith(color: color),
        );
      },
    );
  }
}
