/// Angle / bearing formatting and parsing.
/// Supports DMS display, whole-circle bearings (WCB) and quadrant
/// (reduced) bearings such as "N 30°15'20" E", plus decimal input.
library;

import 'dart:math' as math;

/// Decimal degrees -> DMS string, e.g. 45.3850 -> 45°23'06.0"
String dms(double deg) {
  deg = deg.abs();
  final d = deg.floor();
  final mFull = (deg - d) * 60;
  final m = mFull.floor();
  final s = (mFull - m) * 60;
  final mm = m.toString().padLeft(2, '0');
  final ss = s.toStringAsFixed(1).padLeft(4, '0');
  return "$d°$mm'$ss\"";
}

/// Whole circle bearing formatted as DMS, e.g. 45.385 -> 45°23'06.0"
String wcbString(double wcbDeg) => dms(wcbDeg);

/// Whole circle bearing -> quadrant (reduced) bearing text:
/// 0-90 -> N x E, 90-180 -> S (180-x) E, 180-270 -> S (x-180) W, 270-360 -> N (360-x) W
String quadrantString(double wcbDeg) {
  var a = wcbDeg % 360;
  if (a < 0) a += 360;
  if (a <= 90) return 'N ${dms(a)} E';
  if (a <= 180) return 'S ${dms(180 - a)} E';
  if (a <= 270) return 'S ${dms(a - 180)} W';
  return 'N ${dms(360 - a)} W';
}

final _quadRe = RegExp(
    r"""^\s*([NnSs])\s*([\d.]+)(?:[°d\s]+([\d.]+))?(?:['m\s]+([\d.]+))?"?\s*([EeWw])\s*$""");
final _decRe = RegExp(r'^\s*([\d.]+)\s*$');

/// Parses a bearing into a whole-circle bearing in degrees.
/// Accepted inputs:
///   "45.385"                  -> decimal WCB degrees
///   "N 30 15 20 E"            -> quadrant bearing (deg [min [sec]])
///   "N30.25E", "S45W"         -> compact quadrant
/// Returns null when unparseable.
double? parseBearing(String input) {
  final m = _quadRe.firstMatch(input);
  if (m != null) {
    final deg = double.parse(m.group(2)!);
    final min = m.group(3) != null ? double.parse(m.group(3)!) : 0.0;
    final sec = m.group(4) != null ? double.parse(m.group(4)!) : 0.0;
    final val = deg + min / 60 + sec / 3600;
    final north = m.group(1)!.toUpperCase() == 'N';
    final east = m.group(5)!.toUpperCase() == 'E';
    if (north && east) return val;
    if (!north && east) return 180 - val;
    if (!north && !east) return 180 + val;
    return 360 - val;
  }
  final d = _decRe.firstMatch(input);
  if (d != null) {
    final v = double.parse(d.group(1)!);
    if (v >= 0 && v < 360) return v;
  }
  return null;
}

/// Parses a DMS string like "45 23 06" or "45°23'06"" into decimal degrees.
double? parseDms(String input) {
  final parts = input
      .replaceAll(RegExp('[°\'"dmsDMS]'), ' ')
      .trim()
      .split(RegExp(r'[\s:,]+'))
      .where((s) => s.isNotEmpty)
      .toList();
  if (parts.isEmpty || parts.length > 3) return null;
  final vals = parts.map(double.tryParse).toList();
  if (vals.any((v) => v == null)) return null;
  return vals[0]! +
      (vals.length > 1 ? vals[1]! / 60 : 0) +
      (vals.length > 2 ? vals[2]! / 3600 : 0);
}

/// Moves a point [dist] meters along [wcbDeg] from (e, n). Returns new [e, n].
List<double> march(List<double> pos, double wcbDeg, double dist) {
  final rad = wcbDeg * math.pi / 180;
  return [
    pos[0] + dist * math.sin(rad),
    pos[1] + dist * math.cos(rad),
  ];
}
