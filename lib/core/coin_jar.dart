import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';

// ─────────────────────────── ₹ coin ───────────────────────────

/// A silver ₹ coin seen face-on. Monochrome.
class RupeeCoin extends StatelessWidget {
  final double size;
  const RupeeCoin({super.key, this.size = 34});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const _CoinFacePainter());
}

class _CoinFacePainter extends CustomPainter {
  const _CoinFacePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final c = size.center(Offset.zero);
    // Edge thickness peeking out below the face.
    canvas.drawCircle(c + Offset(0, r * 0.1), r, Paint()..color = const Color(0xFF5E5E5E));
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.45, -0.55),
          radius: 1.15,
          colors: [Colors.white, Color(0xFFD2D2D2), Color(0xFF8E8E8E)],
          stops: [0, 0.55, 1],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    canvas.drawCircle(
      c,
      r * 0.78,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, r * 0.07)
        ..color = const Color(0xFF7A7A7A),
    );
    final tp = TextPainter(
      text: TextSpan(
        text: '₹',
        style: TextStyle(
          fontSize: r * 1.05,
          fontWeight: FontWeight.w900,
          color: const Color(0xFF2E2E2E),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(_CoinFacePainter old) => false;
}

// ─────────────────────────── Jar painter ───────────────────────────

/// Glass jar with a coin slot in the lid, holding a pile of ₹ coins whose
/// height matches [level] (0..1).
class CoinJarPainter extends CustomPainter {
  final double level;
  final int seed;

  /// Idle loop position 0..1 (light sweep, then a sparkle). Null = static.
  final double? idle;
  CoinJarPainter(this.level, {this.seed = 7, this.idle});

  static double lidHeight(Size s) => math.max(10, s.height * 0.065);

  static RRect body(Size s) {
    final top = lidHeight(s) + s.height * 0.03;
    return RRect.fromRectAndCorners(
      Rect.fromLTWH(0, top, s.width, s.height - top),
      topLeft: Radius.circular(s.width * 0.16),
      topRight: Radius.circular(s.width * 0.16),
      bottomLeft: Radius.circular(s.width * 0.2),
      bottomRight: Radius.circular(s.width * 0.2),
    );
  }

  static Rect _inner(Size s) => body(s).outerRect.deflate(math.max(4, s.width * 0.04));

  static double coinWidth(Size s) => _inner(s).width * 0.34;

  /// Y (in jar coordinates) of the top of the coin pile.
  static double pileTop(Size s, double level) {
    final inner = _inner(s);
    final coinH = coinWidth(s) * 0.36;
    return inner.bottom - coinH - (inner.height * 0.9 - coinH) * level.clamp(0, 1);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final jar = body(size);
    final inner = _inner(size);
    final lidH = lidHeight(size);

    // Glass
    canvas.drawRRect(jar, Paint()..color = Colors.white.withValues(alpha: 0.04));

    // Coin pile
    if (level > 0.001) {
      canvas.save();
      canvas.clipRRect(jar.deflate(2));
      final coinW = coinWidth(size);
      final coinH = coinW * 0.36;
      final step = coinH * 0.5;
      final top = pileTop(size, level);
      final layersF = (inner.bottom - coinH / 2 - (top + coinH / 2)) / step + 1;
      final full = layersF.floor();
      for (var l = 0; l <= full; l++) {
        final alpha = l < full ? 1.0 : (layersF - full).clamp(0.0, 1.0);
        if (alpha <= 0) continue;
        final y = inner.bottom - coinH / 2 - l * step;
        final rnd = math.Random(seed * 131 + l);
        final count = l.isEven ? 3 : 4;
        final span = inner.width - coinW * 0.6;
        for (var i = 0; i < count; i++) {
          final x =
              inner.left +
              coinW * 0.3 +
              span * (count == 1 ? 0.5 : i / (count - 1)) +
              (rnd.nextDouble() - 0.5) * coinW * 0.35;
          final dy = (rnd.nextDouble() - 0.5) * coinH * 0.3;
          paintSideCoin(canvas, Offset(x, y + dy), coinW, coinH, alpha, rnd.nextDouble());
        }
      }
      canvas.restore();
    }

    final idle = this.idle;
    if (idle != null) _idle(canvas, size, jar, inner, idle);

    // Glass highlight
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          jar.left + size.width * 0.09,
          jar.top + jar.height * 0.14,
          math.max(3, size.width * 0.035),
          jar.height * 0.45,
        ),
        const Radius.circular(4),
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.18),
    );

    // Outline
    canvas.drawRRect(
      jar,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white.withValues(alpha: 0.75),
    );

    // Neck + lid with coin slot
    final neck = Rect.fromLTWH(size.width * 0.2, lidH - 1, size.width * 0.6, jar.top - lidH + 3);
    canvas.drawRect(neck, Paint()..color = AppColors.bg);
    canvas.drawRect(
      neck,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white.withValues(alpha: 0.75),
    );
    final lid = RRect.fromRectAndRadius(
      Rect.fromLTWH(size.width * 0.14, 0, size.width * 0.72, lidH),
      Radius.circular(lidH * 0.4),
    );
    canvas.drawRRect(lid, Paint()..color = Colors.white);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(size.width / 2, lidH / 2),
          width: size.width * 0.3,
          height: lidH * 0.28,
        ),
        Radius.circular(lidH),
      ),
      Paint()..color = AppColors.bg,
    );
  }

  /// A coin seen from the side (flat ellipse with visible edge).
  static void paintSideCoin(
    Canvas canvas,
    Offset c,
    double w,
    double h,
    double alpha,
    double shade,
  ) {
    final edge = Rect.fromCenter(center: c + Offset(0, h * 0.22), width: w, height: h);
    final face = Rect.fromCenter(center: c, width: w, height: h);
    final g = (0xC8 + (shade * 0x30).round()).clamp(0, 255);
    canvas.drawOval(edge, Paint()..color = Color.fromRGBO(90, 90, 90, alpha));
    canvas.drawOval(
      face,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.fromRGBO(255, 255, 255, alpha), Color.fromRGBO(g, g, g, alpha)],
        ).createShader(face),
    );
    canvas.drawOval(
      face.deflate(w * 0.12),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Color.fromRGBO(110, 110, 110, alpha * 0.8),
    );
  }

  @override
  bool shouldRepaint(CoinJarPainter old) =>
      old.level != level || old.seed != seed || old.idle != idle;

  void _idle(Canvas canvas, Size size, RRect jar, Rect inner, double t) {
    // Empty jar: dashed coin outline on the floor as a hint.
    if (level <= 0.001) {
      final w = coinWidth(size);
      final r = Rect.fromCenter(
        center: Offset(size.width / 2, inner.bottom - w * 0.25),
        width: w,
        height: w * 0.36,
      );
      final a = 0.25 + 0.2 * math.sin(t * 2 * math.pi).abs();
      final dash = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.white.withValues(alpha: a);
      for (var i = 0; i < 16; i += 2) {
        canvas.drawArc(r, i * math.pi / 8, math.pi / 10, false, dash);
      }
      return;
    }

    // 1) A soft band of light sweeps across the glass.
    if (t < 0.4) {
      final p = t / 0.4;
      final x = -size.width * 0.6 + size.width * 2.2 * Curves.easeInOut.transform(p);
      canvas.save();
      canvas.clipRRect(jar);
      canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: 0),
              Colors.white.withValues(alpha: 0.16),
              Colors.white.withValues(alpha: 0),
            ],
            stops: const [0.35, 0.5, 0.65],
          ).createShader(Rect.fromLTWH(x - size.width * 0.5, 0, size.width, size.height)),
      );
      canvas.restore();
    }

    // 2) A sparkle twinkles on the top coin.
    if (t > 0.5 && t < 0.85) {
      final p = (t - 0.5) / 0.35;
      final a = math.sin(p * math.pi);
      final rnd = math.Random(seed);
      final c = Offset(
        inner.left + inner.width * (0.25 + 0.5 * rnd.nextDouble()),
        pileTop(size, level) + coinWidth(size) * 0.12,
      );
      final len = coinWidth(size) * 0.32 * (0.6 + 0.4 * a);
      final paint = Paint()
        ..color = Colors.white.withValues(alpha: a)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round;
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(p * math.pi / 4);
      canvas.drawLine(Offset(-len, 0), Offset(len, 0), paint);
      canvas.drawLine(Offset(0, -len), Offset(0, len), paint);
      canvas.drawCircle(Offset.zero, 2.2 * a, Paint()..color = Colors.white.withValues(alpha: a));
      canvas.restore();
    }
  }
}

// ─────────────────────────── Small jar (goal cards) ───────────────────────────

/// Jar that fills with coins to [progress]. When progress goes up, a few
/// coins drop in through the lid slot.
class CoinJar extends StatefulWidget {
  final double progress;
  final Widget? child;
  final int seed;
  const CoinJar({super.key, required this.progress, this.child, this.seed = 7});

  @override
  State<CoinJar> createState() => _CoinJarState();
}

class _CoinJarState extends State<CoinJar> with TickerProviderStateMixin {
  late final AnimationController _drop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  // Slow idle loop; each jar starts at a different point so they don't sync.
  late final AnimationController _idle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 5200),
  )..repeat();

  @override
  void initState() {
    super.initState();
    _idle.value = (widget.seed.abs() % 100) / 100;
    _idle.repeat();
  }

  @override
  void didUpdateWidget(CoinJar old) {
    super.didUpdateWidget(old);
    if (widget.progress > old.progress) _drop.forward(from: 0);
  }

  @override
  void dispose() {
    _drop.dispose();
    _idle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, cons) {
        final size = Size(cons.maxWidth, cons.maxHeight);
        final coin = CoinJarPainter.coinWidth(size) * 0.8;
        return TweenAnimationBuilder<double>(
          tween: Tween(end: widget.progress),
          duration: const Duration(milliseconds: 1300),
          curve: Curves.easeOutCubic,
          builder: (_, level, _) => AnimatedBuilder(
            animation: Listenable.merge([_drop, _idle]),
            builder: (_, _) {
              final falling = <Widget>[];
              if (_drop.isAnimating) {
                for (var i = 0; i < 3; i++) {
                  final t = ((_drop.value - i * 0.2) / 0.5).clamp(0.0, 1.0);
                  if (t <= 0 || t >= 1) continue;
                  final endY = CoinJarPainter.pileTop(size, level) - coin / 2;
                  final y = -coin + (endY + coin) * Curves.easeIn.transform(t);
                  falling.add(
                    Positioned(
                      left: size.width / 2 - coin / 2 + (i - 1) * coin * 0.35 * t,
                      top: y,
                      child: CoinSpin(
                        t: t,
                        child: RupeeCoin(size: coin),
                      ),
                    ),
                  );
                }
              }
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: CoinJarPainter(level, seed: widget.seed, idle: _idle.value),
                    ),
                  ),
                  ...falling,
                  if (widget.child != null) Positioned.fill(child: Center(child: widget.child)),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

/// Flips a coin around its vertical axis as [t] goes 0 → 1.
class CoinSpin extends StatelessWidget {
  final double t;
  final Widget child;
  const CoinSpin({super.key, required this.t, required this.child});

  @override
  Widget build(BuildContext context) => Transform(
    alignment: Alignment.center,
    transform: Matrix4.identity()
      ..scaleByDouble(math.max(0.12, math.cos(t * math.pi * 3).abs()), 1, 1, 1),
    child: child,
  );
}
