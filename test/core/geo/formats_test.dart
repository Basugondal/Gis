import 'package:flutter_test/flutter_test.dart';

import 'package:cadastral_plot/core/geo/formats.dart';

void main() {
  group('parseBearing', () {
    test('parses quadrant bearing with degree, minute, and second marks', () {
      expect(parseBearing("N 30°15'20\" E"), closeTo(30.2555556, 1e-6));
    });

    test('parses compact quadrant and decimal bearings', () {
      expect(parseBearing('S45W'), 225);
      expect(parseBearing('135.5'), 135.5);
    });
  });
}
