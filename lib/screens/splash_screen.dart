import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/market_controller.dart';
import '../utils/app_colors.dart';
import '../widgets/aurum_logo.dart';
import 'home_shell.dart';

/// Realistic minted 3D gold bullion splash animation using solid yellow-gold hues.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _intro;
  late final AnimationController _ambient;

  late final Animation<double> _coinScale;
  late final Animation<double> _coinSpin;
  late final Animation<double> _coinTilt;
  late final Animation<double> _ringRipple;
  late final Animation<double> _glintSweep;
  late final Animation<double> _textFade;
  late final Animation<double> _textSlide;
  late final Animation<double> _badgeFade;

  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _intro = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );
    _ambient = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();

    _coinScale = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.0, 0.42, curve: Curves.easeOutBack),
    );
    _coinSpin = Tween<double>(begin: math.pi * 1.5, end: 0).animate(
      CurvedAnimation(
        parent: _intro,
        curve: const Interval(0.0, 0.56, curve: Curves.easeOutQuart),
      ),
    );
    _coinTilt = Tween<double>(begin: 0.24, end: 0.0).animate(
      CurvedAnimation(
        parent: _intro,
        curve: const Interval(0.0, 0.58, curve: Curves.easeOutCubic),
      ),
    );
    _ringRipple = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.38, 0.82, curve: Curves.easeOutCubic),
    );
    _glintSweep = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.50, 0.88, curve: Curves.easeInOut),
    );
    _textFade = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.42, 0.72, curve: Curves.easeOut),
    );
    _textSlide = Tween<double>(begin: 22, end: 0).animate(
      CurvedAnimation(
        parent: _intro,
        curve: const Interval(0.42, 0.76, curve: Curves.easeOutCubic),
      ),
    );
    _badgeFade = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.64, 0.94, curve: Curves.easeOut),
    );

    _intro.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrap());
  }

  Future<void> _bootstrap() async {
    final market = context.read<MarketController>();
    await Future.wait([
      Future<void>.delayed(const Duration(milliseconds: 2850)),
      market.initialize().timeout(
            const Duration(seconds: 8),
            onTimeout: () {},
          ),
    ]);
    if (!mounted || _navigated) return;
    _navigated = true;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 520),
        pageBuilder: (context, animation, secondaryAnimation) =>
            const HomeShell(),
        transitionsBuilder: (context, animation, secondary, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(opacity: curved, child: child);
        },
      ),
    );
  }

  @override
  void dispose() {
    _intro.dispose();
    _ambient.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Subtle orbital assay geometry & gold dust on clean obsidian canvas.
          AnimatedBuilder(
            animation: Listenable.merge([_intro, _ambient]),
            builder: (context, _) => CustomPaint(
              painter: _BullionStagePainter(
                ambient: _ambient.value,
                ripple: _ringRipple.value,
                fade: _coinScale.value.clamp(0.0, 1.0),
              ),
            ),
          ),

          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedBuilder(
                    animation: Listenable.merge([_intro, _ambient]),
                    builder: (context, _) {
                      final hoverY =
                          math.sin(_ambient.value * math.pi * 2) * 3.5;
                      final scale =
                          0.55 + 0.45 * _coinScale.value.clamp(0.0, 1.15);
                      final spinCos = math.cos(_coinSpin.value);
                      final edgeDepth = (1 - spinCos.abs()) * 14;

                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Transform.translate(
                            offset: Offset(0, hoverY),
                            child: Transform(
                              alignment: Alignment.center,
                              transform: Matrix4.identity()
                                ..setEntry(3, 2, 0.0014)
                                ..rotateY(_coinSpin.value)
                                ..rotateX(_coinTilt.value)
                                ..scaleByDouble(scale, scale, scale, 1),
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  // Extruded coin thickness visible during 3D spin.
                                  if (edgeDepth > 0.4)
                                    Transform.translate(
                                      offset: Offset(
                                        _coinSpin.value.sign * edgeDepth,
                                        0,
                                      ),
                                      child: Container(
                                        width: 144,
                                        height: 144,
                                        decoration: const BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: AppColors.darkGold,
                                        ),
                                      ),
                                    ),
                                  AurumLogo(
                                    size: 148,
                                    progress: (_intro.value / 0.65).clamp(0.0, 1.0),
                                  ),
                                  // Specular solid highlight sweep across coin face.
                                  if (_glintSweep.value > 0 &&
                                      _glintSweep.value < 1)
                                    ClipOval(
                                      child: SizedBox(
                                        width: 126,
                                        height: 126,
                                        child: CustomPaint(
                                          painter: _CoinGlintPainter(
                                            progress: _glintSweep.value,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          // Realistic ground contact shadow reacting to coin hover/spin.
                          Transform.scale(
                            scaleX: (0.45 + 0.55 * spinCos.abs()) *
                                (1 - hoverY / 60),
                            child: Container(
                              width: 112,
                              height: 10,
                              decoration: BoxDecoration(
                                color: AppColors.gold.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 26),
                  AnimatedBuilder(
                    animation: _intro,
                    builder: (context, _) => Opacity(
                      opacity: _textFade.value,
                      child: Transform.translate(
                        offset: Offset(0, _textSlide.value),
                        child: Column(
                          children: [
                            const MetallicText(
                              'AURUMX',
                              shimmer: true,
                              style: TextStyle(
                                fontFamily: 'Cinzel',
                                fontSize: 42,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 9,
                                height: 1.1,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Opacity(
                              opacity: _badgeFade.value,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.darkGoldSurface,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: AppColors.gold.withValues(alpha: 0.45),
                                  ),
                                ),
                                child: const Text(
                                  'FINE BULLION · 999.9 INTELLIGENCE',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 2.2,
                                    color: AppColors.brightGold,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Bottom solid gold assay progress indicator.
          Positioned(
            left: 0,
            right: 0,
            bottom: 52,
            child: AnimatedBuilder(
              animation: _intro,
              builder: (context, _) => Opacity(
                opacity: _badgeFade.value,
                child: Column(
                  children: [
                    Text(
                      'CONNECTING LIVE BULLION MARKETS',
                      style: TextStyle(
                        fontSize: 10,
                        letterSpacing: 2.2,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary.withValues(alpha: 0.8),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: 140,
                      height: 3.5,
                      alignment: Alignment.centerLeft,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: FractionallySizedBox(
                        widthFactor: _intro.value.clamp(0.08, 1.0),
                        child: Container(
                          height: 3.5,
                          decoration: BoxDecoration(
                            color: AppColors.gold,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BullionStagePainter extends CustomPainter {
  _BullionStagePainter({
    required this.ambient,
    required this.ripple,
    required this.fade,
  });

  final double ambient;
  final double ripple;
  final double fade;

  static final List<_Mote> _motes = _buildMotes();

  static List<_Mote> _buildMotes() {
    final random = math.Random(20261126);
    return List.generate(42, (index) {
      return _Mote(
        angle: random.nextDouble() * math.pi * 2,
        distance: 0.18 + random.nextDouble() * 0.42,
        radius: 1.0 + random.nextDouble() * 2.2,
        speed: (index.isEven ? 1 : -1) * (0.3 + random.nextDouble() * 0.6),
        phase: random.nextDouble() * math.pi * 2,
        opacity: 0.25 + random.nextDouble() * 0.5,
      );
    });
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (fade <= 0) return;
    final center = Offset(size.width / 2, size.height / 2 - 44);
    final baseRadius = math.min(size.width, size.height) * 0.44;

    // Subtle concentric solid precision rings.
    for (var i = 1; i <= 3; i++) {
      canvas.drawCircle(
        center,
        baseRadius * (0.45 + i * 0.22),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = AppColors.gold.withValues(alpha: 0.05 * fade),
      );
    }

    // Expanding golden lock-in shockwave ring.
    if (ripple > 0 && ripple < 1) {
      final rippleRadius = 74 + ripple * 130;
      canvas.drawCircle(
        center,
        rippleRadius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8 * (1 - ripple)
          ..color = AppColors.brightGold.withValues(alpha: 0.45 * (1 - ripple)),
      );
    }

    // Orbiting fine gold motes.
    for (final mote in _motes) {
      final a = mote.angle + ambient * math.pi * 2 * mote.speed;
      final r = baseRadius * mote.distance;
      final pos = center + Offset(math.cos(a) * r, math.sin(a) * r * 0.72);
      final twinkle =
          0.55 + 0.45 * math.sin(ambient * math.pi * 4 + mote.phase);
      canvas.drawCircle(
        pos,
        mote.radius,
        Paint()
          ..color = AppColors.brightGold
              .withValues(alpha: mote.opacity * twinkle * fade),
      );
    }
  }

  @override
  bool shouldRepaint(_BullionStagePainter oldDelegate) =>
      oldDelegate.ambient != ambient ||
      oldDelegate.ripple != ripple ||
      oldDelegate.fade != fade;
}

class _CoinGlintPainter extends CustomPainter {
  _CoinGlintPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final x = -size.width * 0.5 + progress * size.width * 2.0;
    final path = Path()
      ..moveTo(x, 0)
      ..lineTo(x + 26, 0)
      ..lineTo(x - 16, size.height)
      ..lineTo(x - 42, size.height)
      ..close();
    canvas.drawPath(
      path,
      Paint()..color = AppColors.brightGold.withValues(alpha: 0.26),
    );
  }

  @override
  bool shouldRepaint(_CoinGlintPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _Mote {
  const _Mote({
    required this.angle,
    required this.distance,
    required this.radius,
    required this.speed,
    required this.phase,
    required this.opacity,
  });

  final double angle;
  final double distance;
  final double radius;
  final double speed;
  final double phase;
  final double opacity;
}
