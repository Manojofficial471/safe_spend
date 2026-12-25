import 'package:flutter_test/flutter_test.dart';
import 'package:safe_spend/core/updater.dart';

void main() {
  test('finds newer versions by number, not by text', () {
    expect(isNewer('1.0.1', '1.0.0'), isTrue);
    expect(isNewer('1.0.10', '1.0.9'), isTrue);
    expect(isNewer('v2.0', '1.9.9'), isTrue);
    expect(isNewer('1.0.0', '1.0.0'), isFalse);
    expect(isNewer('1.0.9', '1.1.0'), isFalse);
  });

  test('ignores versions it cannot read', () {
    expect(isNewer('', '1.0.0'), isFalse);
    expect(isNewer('1.0.1-beta', '1.0.0'), isFalse);
    expect(isNewer('1.0.1', ''), isFalse);
  });

  test('a normal build has no updater', () => expect(updaterBuild, isFalse));
}
