import 'package:cadastral_plot/core/geo/projection.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('selects the UTM zone from the clicked map location', () {
    expect(utmEpsgForWgs84(24.86, 67.0), 32642);
    expect(utmEpsgForWgs84(-33.9, 18.4), 32734);
  });

  test('rejects map locations outside UTM latitude bounds', () {
    expect(() => utmEpsgForWgs84(85, 0), throwsArgumentError);
  });

  test('map tap coordinates round-trip through the selected UTM zone', () {
    const latitude = 24.86;
    const longitude = 67.0;
    final epsg = utmEpsgForWgs84(latitude, longitude);
    final projected = enFromWgs84(latitude, longitude, epsg);
    final restored = toWgs84(projected.x, projected.y, epsg);

    expect(restored.lat, closeTo(latitude, 1e-6));
    expect(restored.lon, closeTo(longitude, 1e-6));
  });
}
