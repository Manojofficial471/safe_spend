import 'package:flutter_test/flutter_test.dart';
import 'package:safe_spend/core/shake.dart';

void main() {
  final t0 = DateTime(2026, 12, 11, 10);
  DateTime at(int ms) => t0.add(Duration(milliseconds: ms));
  const hard = 30.0; // ≈ 3 g
  const rest = 9.8; // ≈ 1 g

  test('two jolts close together are a shake; resting and walking are not', () {
    final d = ShakeDetector();
    expect(d.add(0, rest, 0, at(0)), isFalse);
    expect(d.add(hard, 0, 0, at(100)), isFalse); // first jolt
    expect(d.add(hard, 0, 0, at(150)), isFalse); // same jolt
    expect(d.add(-hard, 0, 0, at(400)), isTrue); // second jolt → shake
    // Cool-down: the rest of the same shake doesn't fire again.
    expect(d.add(hard, 0, 0, at(700)), isFalse);
    expect(d.add(-hard, 0, 0, at(900)), isFalse);
    // A gentle bump (~1.5 g) never counts.
    final g = ShakeDetector();
    for (var i = 0; i < 20; i++) {
      expect(g.add(0, 15, 0, at(i * 100)), isFalse);
    }
  });

  test('jolts too far apart are not a shake', () {
    final d = ShakeDetector();
    expect(d.add(hard, 0, 0, at(0)), isFalse);
    expect(d.add(hard, 0, 0, at(1500)), isFalse);
    expect(d.add(hard, 0, 0, at(1800)), isTrue);
  });
}
