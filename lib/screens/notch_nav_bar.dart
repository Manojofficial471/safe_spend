// Bottom navigation bar (same as GJ Bill) with a curved notch that cradles a floating
// circle. When the tab changes, the notch + circle glide to the new tab.
import 'package:flutter/material.dart';

class NotchNavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  const NotchNavItem({required this.icon, required this.activeIcon, required this.label});
}

class NotchNavBar extends StatelessWidget {
  final List<NotchNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;
  final Color barColor;
  final Color circleColor;
  final Color activeColor;
  final Color inactiveColor;
  final Color circleIconColor;

  const NotchNavBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
    this.barColor = const Color(0xFF121212),
    this.circleColor = Colors.white,
    this.activeColor = Colors.white,
    this.inactiveColor = const Color(0xFF7A7A7A),
    this.circleIconColor = Colors.black,
  });

  // Geometry
  static const double _top = 26; // space above the bar for the circle
  static const double _barHeight = 66;
  static const double _circleR = 26;
  static const double _notchR = 34; // circle radius + gap
  static const double _shoulder = 14;
  static const Duration _duration = Duration(milliseconds: 420);

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: currentIndex.toDouble()),
      duration: _duration,
      curve: Curves.easeInOutCubicEmphasized,
      builder: (context, pos, _) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            final slot = w / items.length;
            final cx = slot * (pos + 0.5);

            return SizedBox(
              height: _top + _barHeight + bottomInset,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // Bar with the moving notch
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _NotchPainter(
                        cx: cx,
                        top: _top,
                        notchR: _notchR,
                        shoulder: _shoulder,
                        color: barColor,
                      ),
                    ),
                  ),

                  // Floating circle
                  Positioned(
                    left: cx - _circleR,
                    top: _top + _notchR - 6 - _circleR * 2,
                    child: _Circle(
                      radius: _circleR,
                      color: circleColor,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 260),
                        transitionBuilder: (child, anim) => ScaleTransition(
                          scale: anim,
                          child: RotationTransition(
                            turns: Tween(begin: -0.15, end: 0.0).animate(anim),
                            child: child,
                          ),
                        ),
                        child: Icon(
                          items[currentIndex].activeIcon,
                          key: ValueKey(currentIndex),
                          color: circleIconColor,
                          size: 24,
                        ),
                      ),
                    ),
                  ),

                  // Tap targets, icons and labels
                  Positioned(
                    left: 0,
                    right: 0,
                    top: _top,
                    height: _barHeight,
                    child: Row(
                      children: List.generate(items.length, (i) {
                        // 1 when this slot is (or is becoming) selected.
                        final t = (1 - (pos - i).abs()).clamp(0.0, 1.0);
                        return Expanded(
                          child: Semantics(
                            selected: i == currentIndex,
                            button: true,
                            label: items[i].label,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => onTap(i),
                              child: _Slot(
                                item: items[i],
                                t: t,
                                activeColor: activeColor,
                                inactiveColor: inactiveColor,
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _Slot extends StatelessWidget {
  final NotchNavItem item;
  final double t;
  final Color activeColor;
  final Color inactiveColor;

  const _Slot({
    required this.item,
    required this.t,
    required this.activeColor,
    required this.inactiveColor,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.topCenter,
      children: [
        // Resting icon — fades/sinks away as the circle arrives.
        Positioned(
          top: 13 + 10 * t,
          child: Opacity(
            opacity: 1 - t,
            child: Icon(item.icon, size: 22, color: inactiveColor),
          ),
        ),
        // Label — slides down under the circle and turns white.
        Positioned(
          top: 39 + 4 * t,
          child: Text(
            item.label,
            maxLines: 1,
            style: TextStyle(
              fontSize: 9.5,
              letterSpacing: 0.2,
              fontWeight: t > 0.5 ? FontWeight.w700 : FontWeight.w500,
              color: Color.lerp(inactiveColor, activeColor, t),
            ),
          ),
        ),
      ],
    );
  }
}

class _Circle extends StatelessWidget {
  final double radius;
  final Color color;
  final Widget child;

  const _Circle({required this.radius, required this.color, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: radius * 2,
      height: radius * 2,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _NotchPainter extends CustomPainter {
  final double cx;
  final double top;
  final double notchR;
  final double shoulder;
  final Color color;

  _NotchPainter({
    required this.cx,
    required this.top,
    required this.notchR,
    required this.shoulder,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final depth = notchR;
    final x = cx;

    // Top corners shrink when the notch slides close to an edge.
    final cl = (x - notchR - shoulder).clamp(0.0, 26.0);
    final cr = (w - (x + notchR + shoulder)).clamp(0.0, 26.0);

    final p = Path()
      ..moveTo(0, top + cl)
      ..quadraticBezierTo(0, top, cl, top)
      ..lineTo(x - notchR - shoulder, top)
      // left shoulder → bowl bottom
      ..cubicTo(x - notchR + 2, top, x - notchR + 2, top + depth, x, top + depth)
      // bowl bottom → right shoulder
      ..cubicTo(x + notchR - 2, top + depth, x + notchR - 2, top, x + notchR + shoulder, top)
      ..lineTo(w - cr, top)
      ..quadraticBezierTo(w, top, w, top + cr)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();

    canvas.drawShadow(p, Colors.black, 8, false);
    canvas.drawPath(p, Paint()..color = color);
    canvas.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = const Color(0x24FFFFFF),
    );
  }

  @override
  bool shouldRepaint(_NotchPainter old) => old.cx != cx || old.color != color;
}
