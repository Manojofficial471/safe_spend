import 'dart:math' as math;

import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'coin_jar.dart';

const appName = 'KaasuWise';
const appNameTamil = 'காசுவைஸ்';

/// The KaasuWise mark: a friendly owl in a graduation cap ("wise") with ₹
/// on its chest, same as the app icon. [blink] 0 → 1 closes the eyes,
/// [look] −1 → 1 moves the pupils, [tilt] turns the body (radians) and
/// [swing] swings the cap's tassel (radians).
class KaasuMarkPainter extends CustomPainter {
  final double blink, look, tilt, swing;

  /// 0 = wings folded; up to ~1.3 = wings raised (radians) while flying.
  final double flap;
  const KaasuMarkPainter({
    this.blink = 0,
    this.look = 0,
    this.tilt = 0,
    this.swing = 0,
    this.flap = 0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 100;
    Offset o(double x, double y) => Offset(x * u, y * u);
    final white = Paint()..color = Colors.white;
    final black = Paint()..color = Colors.black;
    Rect oval(double cx, double cy, double rx, double ry) =>
        Rect.fromCenter(center: o(cx, cy), width: rx * 2 * u, height: ry * 2 * u);

    canvas.save();
    final pivot = o(50, 86);
    canvas.translate(pivot.dx, pivot.dy);
    canvas.rotate(tilt);
    canvas.translate(-pivot.dx, -pivot.dy);

    // Feet, wings, body (black gap separates the wings).
    for (final sx in [-1.0, 1.0]) {
      canvas.drawOval(oval(50 + sx * 7.8, 85.2, 3.9, 1.8), white);
      // Wings hinge at the shoulder and swing outward/upward when flapping.
      final shoulder = o(50 + sx * 22, 50);
      canvas.save();
      canvas.translate(shoulder.dx, shoulder.dy);
      canvas.rotate(-sx * flap);
      canvas.translate(-shoulder.dx, -shoulder.dy);
      final grow = 1 + flap * 0.25; // wings spread a little wider in flight
      canvas.drawOval(oval(50 + sx * (24.9 + flap * 3), 62.5, 6.8, 14.6 * grow), white);
      canvas.restore();
    }
    canvas.drawCircle(o(50, 57.1), 28.3 * u, black);
    canvas.drawCircle(o(50, 57.1), 26.6 * u, white);

    // Eyes: black rim, white eye, pupil (follows [look]) with a shine.
    for (final ex in [40.0, 60.0]) {
      final c = o(ex, 52.7);
      canvas.drawCircle(c, 9.4 * u, black);
      canvas.drawCircle(c, 7.6 * u, white);
      final pupil = c + Offset((0.6 + look * 2.4) * u, 0.8 * u);
      canvas.drawCircle(pupil, 4.7 * u, black);
      canvas.drawCircle(pupil + Offset(1.6 * u, -1.9 * u), 1.5 * u, white);
      if (blink > 0) {
        // Eyelid slides down over the white of the eye, lash line when shut.
        canvas.save();
        canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: 7.7 * u)));
        final top = c.dy - 7.7 * u;
        final lid = top + 15.4 * u * blink;
        canvas.drawRect(Rect.fromLTRB(c.dx - 8 * u, top, c.dx + 8 * u, lid), white);
        canvas.restore();
        if (blink > 0.85) {
          canvas.drawArc(
            Rect.fromCircle(center: Offset(c.dx, lid - 3 * u), radius: 5 * u),
            0.35,
            2.44,
            false,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.3 * u
              ..strokeCap = StrokeCap.round
              ..color = Colors.black,
          );
        }
      }
    }

    // Beak
    canvas.drawPath(Path()..addPolygon([o(47.5, 59.8), o(52.5, 59.8), o(50, 64.6)], true), black);

    // ₹ on the chest with little feather marks
    final tp = TextPainter(
      text: TextSpan(
        text: '₹',
        style: TextStyle(
          fontSize: 13.7 * u,
          fontWeight: FontWeight.w900,
          color: Colors.black,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final chest = o(50, 73.4);
    tp.paint(canvas, Offset(chest.dx - tp.width / 2, chest.dy - tp.height / 2));
    final feather = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9 * u
      ..strokeJoin = StrokeJoin.round
      ..color = Colors.black;
    for (final sx in [-1.0, 1.0]) {
      for (final (k, y) in [(0, 70.3), (1, 75.2)]) {
        final x = 50 + sx * (11.7 + k * 1.4);
        canvas.drawPath(
          Path()
            ..moveTo((x - 1.8) * u, y * u)
            ..lineTo(x * u, (y + 1.6) * u)
            ..lineTo((x + 1.8) * u, y * u),
          feather,
        );
      }
    }

    // Graduation cap: board, band, brim line, swinging tassel.
    canvas.drawPath(
      Path()..addPolygon([o(50, 13.7), o(78.7, 23.6), o(50, 33.6), o(21.3, 23.6)], true),
      white,
    );
    canvas.drawRect(Rect.fromPoints(o(38.3, 27.3), o(61.7, 34.4)), white);
    canvas.drawRect(Rect.fromPoints(o(38.3, 34.4), o(61.7, 35.4)), black);
    canvas.save();
    final knot = o(74.2, 25.2);
    canvas.translate(knot.dx, knot.dy);
    canvas.rotate(swing);
    canvas.drawLine(
      Offset.zero,
      Offset(0, 13 * u),
      Paint()
        ..strokeWidth = 1.3 * u
        ..color = Colors.white,
    );
    canvas.drawCircle(Offset(0, 14.2 * u), 2.4 * u, white);
    canvas.restore();

    canvas.restore();
  }

  @override
  bool shouldRepaint(KaasuMarkPainter old) =>
      old.blink != blink ||
      old.look != look ||
      old.tilt != tilt ||
      old.swing != swing ||
      old.flap != flap;
}

/// Static mark (no animation), e.g. for small places.
class KaasuMark extends StatelessWidget {
  final double size;
  const KaasuMark({super.key, this.size = 32});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const KaasuMarkPainter());
}

/// Home header logo: the owl pops in (tassel swinging) and blinks; then it blinks every few
/// seconds and now and then looks around. Tap it for a nod and a double blink.
class KaasuLogo extends StatefulWidget {
  final double size;
  final bool showTamil;
  const KaasuLogo({super.key, this.size = 44, this.showTamil = true});

  /// Home puts this on its coin jar so the owl knows where to fly.
  static final jarKey = GlobalKey(debugLabel: 'homeJar');

  @override
  State<KaasuLogo> createState() => _KaasuLogoState();
}

class _KaasuLogoState extends State<KaasuLogo> with TickerProviderStateMixin {
  // Entry: pop in, wordmark fades in, one blink.
  late final _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))
    ..forward();
  // Idle: one 7 s cycle; every other cycle the owl looks around.
  late final _idle = AnimationController(vsync: this, duration: const Duration(seconds: 7));
  // Tap: a nod and two quick blinks.
  late final _tap = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  int _cycle = 0;

  // Flight: tap → the owl flies around the screen and lands back here.
  late final _flight = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  );
  final _markKey = GlobalKey();
  late final _heistCtl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 5600),
  );
  OverlayEntry? _flyer;
  bool get _flying => _flyer != null;

  @override
  void initState() {
    super.initState();
    _intro.addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) _idle.forward(from: 0);
    });
    _idle.addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) {
        _cycle++;
        _idle.forward(from: 0);
      }
    });
  }

  @override
  void dispose() {
    _flyer?.remove();
    _intro.dispose();
    _idle.dispose();
    _tap.dispose();
    _flight.dispose();
    _heistCtl.dispose();
    _tapTimer?.cancel();
    super.dispose();
  }

  // Taps are counted briefly: 1 → fly around, 3 → try to steal a coin.
  int _taps = 0;
  Timer? _tapTimer;

  void _poke() {
    if (_flying || !_intro.isCompleted) return;
    _taps++;
    _tapTimer?.cancel();
    if (_taps >= 3) {
      _taps = 0;
      _heist();
      return;
    }
    _tapTimer = Timer(const Duration(milliseconds: 380), () {
      _taps = 0;
      if (mounted && !_flying) _fly();
    });
  }

  /// The owl (with a soft dark halo so it shows over white cards) centred
  /// on [pos] at size [s].
  static Widget _owlSprite(Offset pos, double s, KaasuMarkPainter p) => Positioned(
    left: pos.dx - s / 2,
    top: pos.dy - s / 2,
    child: Stack(
      children: [
        ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
          child: ColorFiltered(
            colorFilter: const ColorFilter.mode(Colors.black, BlendMode.srcIn),
            child: CustomPaint(size: Size.square(s), painter: p),
          ),
        ),
        CustomPaint(size: Size.square(s), painter: p),
      ],
    ),
  );

  /// Header owl's centre on screen, or null if it isn't laid out.
  Offset? get _homeSpot {
    final box = _markKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached) return null;
    return box.localToGlobal(box.size.center(Offset.zero));
  }

  void _launch(AnimationController c, Widget Function(double t) frame) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    _flyer = OverlayEntry(
      builder: (_) => IgnorePointer(
        child: AnimatedBuilder(animation: c, builder: (_, _) => frame(c.value)),
      ),
    );
    overlay.insert(_flyer!);
    setState(() {});
    HapticFeedback.lightImpact();
    c.forward(from: 0).whenComplete(() {
      _flyer?.remove();
      _flyer = null;
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() {});
      _tap.forward(from: 0); // landing nod + blink
    });
  }

  /// Lifts the owl into an overlay, flies a loop over the screen along a
  /// smooth spline, then lands it back in the header.
  void _fly() {
    final home = _homeSpot;
    if (home == null) {
      _tap.forward(from: 0);
      return;
    }
    final screen = MediaQuery.sizeOf(context);
    final w = screen.width, h = screen.height;
    // Take off up-right, swoop down the right side, cross low, loop up the
    // left and glide home.
    final path = CatmullRomSpline(
      [
        home,
        Offset(w * 0.45, home.dy + 30),
        Offset(w * 0.78, h * 0.2),
        Offset(w * 0.8, h * 0.45),
        Offset(w * 0.5, h * 0.6),
        Offset(w * 0.2, h * 0.48),
        Offset(w * 0.25, h * 0.25),
        Offset(home.dx + 30, home.dy + 60),
        home,
      ],
      startHandle: home + const Offset(-40, 40),
      endHandle: home + const Offset(-20, -60),
    );
    final size = widget.size;
    _launch(_flight, (t) {
      final e = Curves.easeInOutSine.transform(t);
      final pos = path.transform(e);
      final v = path.transform((e + 0.01).clamp(0.0, 1.0)) - pos;
      // Bank into turns; grow as it "comes closer" mid-flight.
      final bank = (v.dx * 0.03).clamp(-0.35, 0.35);
      final scale = 1 + 0.9 * math.sin(math.pi * t);
      // Fast flaps in the air, slowing to a glide for landing.
      final landing = ((t - 0.82) / 0.18).clamp(0.0, 1.0);
      final flap = (0.65 + 0.6 * math.sin(t * math.pi * 2 * 11)) * (1 - landing);
      return Stack(
        children: [
          _owlSprite(
            pos,
            size * scale,
            KaasuMarkPainter(
              flap: flap,
              tilt: bank,
              swing: -bank * 2 + math.sin(t * 40) * 0.25,
              look: (v.dx / 6).clamp(-1.0, 1.0),
            ),
          ),
        ],
      );
    });
  }

  /// Triple tap: the owl flies to the coin jar, reaches in, pulls out a ₹
  /// coin… which slips and drops back in. It sulks, then flies home.
  void _heist() {
    final home = _homeSpot;
    final jarBox = KaasuLogo.jarKey.currentContext?.findRenderObject() as RenderBox?;
    if (home == null || jarBox == null || !jarBox.attached) return _fly();
    final jar = jarBox.localToGlobal(Offset.zero) & jarBox.size;
    final screen = MediaQuery.sizeOf(context);
    if (jar.bottom < 0 || jar.top > screen.height) return _fly(); // jar scrolled away

    final s = widget.size * 1.5;
    final mouthY = jar.top + jar.height * 0.1; // opening at the top of the jar
    final hover = Offset(jar.center.dx, mouthY - s * 0.55);
    final dipped = Offset(jar.center.dx, mouthY - s * 0.05);
    // Proudly lifted well above the jar so the coin is clearly visible.
    final high = hover - Offset(0, s * 0.55);
    final there = CatmullRomSpline(
      [
        home,
        Offset(home.dx + 50, home.dy + 10),
        Offset((home.dx + hover.dx) / 2 + 40, (home.dy + hover.dy) / 2 - 30),
        hover,
      ],
      startHandle: home + const Offset(-30, 40),
      endHandle: hover + const Offset(0, 60),
    );
    final back = CatmullRomSpline(
      [high, Offset(high.dx + 70, high.dy - 30), Offset(home.dx + 30, home.dy + 50), home],
      startHandle: high + const Offset(-40, 40),
      endHandle: home + const Offset(-20, -60),
    );
    final coinSize = s * 0.42;
    var clinked = false;

    // Phases (0 → 1): fly there · hover · dip in · rummage · pull up with
    // the coin · it slips · sulk · fly home.
    double seg(double t, double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);

    _launch(_heistCtl, (t) {
      var pos = hover;
      var flap = 0.0, tilt = 0.0, blink = 0.0, look = 0.0, scale = 1.0;
      Offset? coin; // where the coin is, if visible
      var clip = false; // hide anything below the jar's mouth
      var bubble = 0.0;
      final flutter = math.sin(t * math.pi * 2 * 18);

      if (t < 0.2) {
        final e = Curves.easeInOutSine.transform(seg(t, 0, 0.2));
        pos = there.transform(e);
        flap = 0.7 + 0.55 * flutter;
        tilt = ((there.transform((e + 0.02).clamp(0.0, 1.0)) - pos).dx * 0.02).clamp(-0.3, 0.3);
        scale = 0.67 + 0.33 * e;
      } else if (t < 0.28) {
        // Hover over the jar, eyeing the coins.
        pos = hover + Offset(0, math.sin(seg(t, 0.2, 0.28) * math.pi * 2) * 3);
        flap = 0.6 + 0.5 * flutter;
        look = math.sin(seg(t, 0.2, 0.28) * math.pi * 2) * 0.8;
      } else if (t < 0.36) {
        // Dip in head-first.
        pos = Offset.lerp(hover, dipped, Curves.easeIn.transform(seg(t, 0.28, 0.36)))!;
        flap = 0.25;
        clip = true;
      } else if (t < 0.44) {
        // Rummaging inside.
        pos = dipped + Offset(math.sin(seg(t, 0.36, 0.44) * math.pi * 6) * 4, 0);
        tilt = math.sin(seg(t, 0.36, 0.44) * math.pi * 6) * 0.15;
        flap = 0.3 + 0.2 * flutter;
        clip = true;
      } else if (t < 0.56) {
        // Heave up with the coin, straining, until it's well above the jar.
        final e = Curves.easeOut.transform(seg(t, 0.44, 0.56));
        pos = Offset.lerp(dipped, high, e)! + Offset(math.sin(t * 90) * 1.5, 0);
        flap = 0.9 + 0.4 * flutter;
        tilt = math.sin(t * 70) * 0.06;
        coin = pos + Offset(0, s * 0.55);
        clip = true;
      } else if (t < 0.64) {
        // The coin slips from its feet and drops back into the jar. Clink.
        final e = seg(t, 0.56, 0.64);
        pos = high + Offset(0, -6 * e);
        flap = 0.8 + 0.4 * flutter;
        final drop = (high.dy + s * 0.55 - mouthY).abs() + jar.height * 0.5;
        coin = high + Offset(0, s * 0.55 + e * e * drop);
        clip = true;
        blink = e > 0.6 ? 0.3 : 0;
        look = 0;
        if (e > 0.6 && !clinked) {
          clinked = true;
          HapticFeedback.lightImpact();
          Future.delayed(const Duration(milliseconds: 90), HapticFeedback.selectionClick);
        }
      } else if (t < 0.78) {
        // Sulk: droopy eyes, slow head shake, "So close…".
        final e = seg(t, 0.64, 0.78);
        pos = high + Offset(0, -6 + 4 * e);
        flap = 0.35 + 0.25 * flutter;
        blink = 0.5;
        tilt = math.sin(e * math.pi * 4) * 0.18;
        bubble = math.sin(e * math.pi).clamp(0.0, 1.0) * 1.6;
      } else {
        // Fly home.
        final e = Curves.easeInOutSine.transform(seg(t, 0.78, 1));
        pos = back.transform(e);
        final landing = seg(t, 0.94, 1);
        flap = (0.65 + 0.55 * flutter) * (1 - landing);
        tilt = ((back.transform((e + 0.02).clamp(0.0, 1.0)) - pos).dx * 0.02).clamp(-0.3, 0.3);
        scale = 1 - 0.33 * e;
        blink = e < 0.3 ? 0.5 * (1 - e / 0.3) : 0;
      }

      final owlSize = s * scale;
      final owl = _owlSprite(
        pos,
        owlSize,
        KaasuMarkPainter(
          flap: flap,
          tilt: tilt,
          blink: blink,
          look: look,
          swing: -tilt * 2 + math.sin(t * 50) * 0.2,
        ),
      );
      final coinW = coin == null
          ? null
          : Positioned(
              left: coin.dx - coinSize / 2,
              top: coin.dy - coinSize / 2,
              child: CoinSpin(
                t: t * 3,
                child: RupeeCoin(size: coinSize),
              ),
            );
      final layer = Stack(clipBehavior: Clip.none, children: [?coinW, owl]);
      return Stack(
        children: [
          // While reaching in, everything below the jar's mouth is hidden so
          // the owl and the coin look like they're inside the jar.
          if (clip)
            ClipRect(
              clipper: _AboveLine(mouthY),
              child: SizedBox.fromSize(size: screen, child: layer),
            )
          else
            SizedBox.fromSize(size: screen, child: layer),
          if (bubble > 0)
            Positioned(
              left: pos.dx - 46,
              top: pos.dy - s * 0.95,
              child: Opacity(
                opacity: bubble.clamp(0.0, 1.0),
                child: Container(
                  width: 92,
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'So close…',
                    style: TextStyle(
                      color: Colors.black,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    });
  }

  /// A blink shaped as close-then-open within [from, from + len].
  static double _blinkAt(double t, double from, [double len = 0.05]) {
    if (t < from || t > from + len) return 0;
    final x = (t - from) / len;
    return math.sin(x * math.pi);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _poke,
      behavior: HitTestBehavior.opaque,
      child: AnimatedBuilder(
        animation: Listenable.merge([_intro, _idle, _tap, _flight, _heistCtl]),
        builder: (_, _) {
          final i = _intro.value;
          final pop = Curves.easeOutBack.transform((i / 0.5).clamp(0.0, 1.0));
          final word = Curves.easeOut.transform(((i - 0.35) / 0.45).clamp(0.0, 1.0));
          var blink = _blinkAt(i, 0.62, 0.22);

          final t = _idle.value;
          var look = 0.0;
          if (_intro.isCompleted) {
            blink = math.max(blink, _blinkAt(t, 0.02, 0.035));
            blink = math.max(blink, _blinkAt(t, 0.78, 0.035));
            if (_cycle.isOdd && t > 0.3 && t < 0.62) {
              // Look left, then right, then back.
              look = math.sin((t - 0.3) / 0.32 * math.pi * 2) * 0.9;
            }
          }
          final k = _tap.value;
          blink = math.max(blink, math.max(_blinkAt(k, 0.1, 0.2), _blinkAt(k, 0.38, 0.2)));
          final tilt = look * 0.07 + math.sin(k * math.pi * 3) * (1 - k) * 0.22;
          // The tassel lags behind the head, so it swings the other way.
          final swing = -tilt * 2.2 + math.sin(i * math.pi * 4) * (1 - i) * 0.5 + look * -0.25;

          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Transform.scale(
                scale: pop.clamp(0.0, 1.2),
                // Hidden while its flying copy is in the air.
                child: Opacity(
                  opacity: _flying ? 0 : 1,
                  child: CustomPaint(
                    key: _markKey,
                    size: Size.square(widget.size),
                    painter: KaasuMarkPainter(blink: blink, look: look, tilt: tilt, swing: swing),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Opacity(
                opacity: word,
                child: Transform.translate(
                  offset: Offset(-8 * (1 - word), 0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: 'Kaasu',
                              style: TextStyle(fontWeight: FontWeight.w900),
                            ),
                            TextSpan(
                              text: 'Wise',
                              style: TextStyle(fontWeight: FontWeight.w400),
                            ),
                          ],
                        ),
                        style: TextStyle(fontSize: 17, letterSpacing: -0.4, height: 1.1),
                      ),
                      if (widget.showTamil)
                        const Text(
                          appNameTamil,
                          style: TextStyle(
                            fontSize: 9,
                            color: Color(0xFF8C8C8C),
                            fontWeight: FontWeight.w600,
                            height: 1.2,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Clips to everything above [y] (screen coordinates).
class _AboveLine extends CustomClipper<Rect> {
  final double y;
  const _AboveLine(this.y);
  @override
  Rect getClip(Size size) => Rect.fromLTRB(-200, -200, size.width + 200, y);
  @override
  bool shouldReclip(_AboveLine old) => old.y != y;
}
