import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:sensors_plus/sensors_plus.dart';

/// Decides when accelerometer readings are a deliberate shake: two strong
/// jolts within [window], then quiet for [cooldown] so one shake fires once.
class ShakeDetector {
  final double threshold; // in g (gravity included, so resting ≈ 1 g)
  final Duration window;
  final Duration cooldown;
  ShakeDetector({
    this.threshold = 2.6,
    this.window = const Duration(milliseconds: 700),
    this.cooldown = const Duration(milliseconds: 1500),
  });

  DateTime? _firstJolt;
  DateTime? _lastJolt;
  DateTime? _lastShake;

  /// Feed one reading (m/s²); returns true when it completes a shake.
  bool add(double x, double y, double z, DateTime t) {
    final g = math.sqrt(x * x + y * y + z * z) / 9.80665;
    if (g < threshold) return false;
    if (_lastShake != null && t.difference(_lastShake!) < cooldown) return false;
    // Readings of one jolt arrive close together: count jolts 120 ms apart.
    if (_lastJolt != null && t.difference(_lastJolt!) < const Duration(milliseconds: 120)) {
      return false;
    }
    _lastJolt = t;
    if (_firstJolt == null || t.difference(_firstJolt!) > window) {
      _firstJolt = t;
      return false;
    }
    _firstJolt = null;
    _lastShake = t;
    return true;
  }
}

/// Listens to the accelerometer while started.
class ShakeListener {
  final VoidCallback onShake;
  final _detector = ShakeDetector();
  StreamSubscription<AccelerometerEvent>? _sub;
  ShakeListener(this.onShake);

  void start() {
    if (_sub != null) return;
    try {
      _sub = accelerometerEventStream(samplingPeriod: SensorInterval.gameInterval).listen(
        (e) {
          if (_detector.add(e.x, e.y, e.z, DateTime.now())) onShake();
        },
        onError: (_) => stop(),
        cancelOnError: true,
      );
    } catch (e) {
      debugPrint('Shake detection unavailable: $e');
    }
  }

  void stop() {
    _sub?.cancel();
    _sub = null;
  }
}
