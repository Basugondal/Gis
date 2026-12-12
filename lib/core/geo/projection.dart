/// Coordinate reference system handling: proj4dart-based UTM conversions and
/// the "UTM Finder" that suggests the best UTM zone / EPSG code for a set of
/// surveyed Easting/Northing points.
library;

import 'package:latlong2/latlong.dart';
import 'package:proj4dart/proj4dart.dart';

import '../models.dart';

final Map<String, Projection> _projCache = {};

/// proj4 definition for a WGS84 UTM EPSG code (326xx northern, 327xx southern).
String proj4DefForEpsg(int epsg) {
  if (epsg >= 32601 && epsg <= 32660) {
    return '+proj=utm +zone=${epsg - 32600} +datum=WGS84 +units=m +no_defs';
  }
  if (epsg >= 32701 && epsg <= 32760) {
    return '+proj=utm +zone=${epsg - 32700} +south +datum=WGS84 +units=m +no_defs';
  }
  throw ArgumentError(
      'EPSG:$epsg is not a built-in WGS84 UTM code. Extend proj4DefForEpsg '
      'with definitions from epsg.io to support national grids / State Plane.');
}

Projection projForEpsg(int epsg) {
  final name = 'EPSG:$epsg';
  return _projCache[name] ??=
      Projection.add(name, proj4DefForEpsg(epsg));
}

class LngLat {
  final double lon;
  final double lat;
  const LngLat(this.lon, this.lat);
}

/// Selects the WGS84 UTM zone for a point clicked on a map.
int utmEpsgForWgs84(double lat, double lon) {
  if (lat < -80 || lat > 84 || lon < -180 || lon > 180) {
    throw ArgumentError('Map survey points must be within the UTM bounds.');
  }
  final zone = (((lon + 180) / 6).floor() + 1).clamp(1, 60);
  return (lat >= 0 ? 32600 : 32700) + zone;
}

/// Projected Easting/Northing -> WGS84 longitude/latitude.
LngLat toWgs84(double e, double n, int epsg) {
  final p = projForEpsg(epsg).transform(Projection.WGS84, Point(x: e, y: n));
  return LngLat(p.x, p.y);
}

/// WGS84 longitude/latitude -> projected Easting/Northing.
Point enFromWgs84(double lat, double lon, int epsg) =>
    Projection.WGS84.transform(projForEpsg(epsg), Point(x: lon, y: lat));

class UtmSuggestion {
  final int zone; // 1..60
  final bool south;
  final int epsg;
  final double fitRatio; // fraction of sample points valid in this zone
  final double midLat;
  final double midLon;
  const UtmSuggestion(this.zone, this.south, this.epsg, this.fitRatio,
      this.midLat, this.midLon);

  String get title => 'UTM Zone $zone${south ? 'S' : 'N'} (EPSG:$epsg)';
}

/// UTM Finder core: reverse-tests every UTM zone against the survey points.
/// A zone is a candidate when the inverse projection lands inside the zone's
/// own longitude band with sensible easting/northing values.
List<UtmSuggestion> suggestUtmZones(List<SurveyPoint> points,
    {int maxSamples = 30}) {
  final pool = List<SurveyPoint>.from(points);
  pool.shuffle();
  final sample = pool.length <= maxSamples ? pool : pool.sublist(0, maxSamples);
  final out = <UtmSuggestion>[];
  for (final south in [false, true]) {
    for (var zone = 1; zone <= 60; zone++) {
      final epsg = (south ? 32700 : 32600) + zone;
      Projection proj;
      try {
        proj = projForEpsg(epsg);
      } catch (_) {
        continue;
      }
      int fit = 0;
      double latSum = 0, lonSum = 0;
      for (final p in sample) {
        final ll = proj.transform(Projection.WGS84, Point(x: p.e, y: p.n));
        final lonMin = (zone - 1) * 6 - 180;
        final lonMax = lonMin + 6;
        final eOk = p.e >= 100000 && p.e <= 999999;
        final nOk =
            south ? p.n >= 0 && p.n <= 10000000 : p.n >= 0 && p.n <= 10000000;
        final lonOk = ll.x >= lonMin && ll.x < lonMax;
        final latOk = ll.y > -80 && ll.y < 84;
        if (eOk && nOk && lonOk && latOk) {
          fit++;
          latSum += ll.y;
          lonSum += ll.x;
        }
      }
      final ratio = sample.isEmpty ? 0.0 : fit / sample.length;
      if (fit > 0) {
        out.add(UtmSuggestion(
            zone, south, epsg, ratio, latSum / fit, lonSum / fit));
      }
    }
  }
  out.sort((a, b) => b.fitRatio.compareTo(a.fitRatio));
  return out;
}

/// Quick country -> typical UTM EPSG shortcuts shown in the UTM Finder UI.
const Map<String, List<int>> countryEpsg = {
  'Nigeria': [32631, 32632, 32633],
  'Pakistan': [32642, 32643],
  'India': [32643, 32644, 32645, 32646],
  'Kenya': [32636, 32637],
  'Saudi Arabia': [32637, 32638, 32639, 32640],
  'UAE': [32639, 32640],
  'Turkey': [32636, 32637, 32638, 32639],
  'United Kingdom': [32630],
  'Germany': [32631, 32632],
  'France': [32630, 32631],
  'Indonesia': [32648, 32649, 32650],
  'Brazil': [32722, 32723, 32724],
  'USA (mainland)': [32614, 32615, 32616, 32617, 32618],
};

/// Human title for known EPSG codes.
String epsgTitle(int epsg) {
  try {
    proj4DefForEpsg(epsg);
    final south = epsg >= 32701 && epsg <= 32760;
    final zone = epsg - (south ? 32700 : 32600);
    return 'WGS 84 / UTM Zone $zone${south ? 'S' : 'N'}';
  } catch (_) {
    return 'EPSG:$epsg (custom)';
  }
}

/// Converts plan points to WGS84 LatLng list (for flutter_map).
List<LatLng> planToLatLng(Plan plan) {
  return plan.ring.map((p) {
    final ll = toWgs84(p.e, p.n, plan.epsg);
    return LatLng(ll.lat, ll.lon);
  }).toList();
}
