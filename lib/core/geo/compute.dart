/// Survey computations: distances, whole-circle / quadrant bearings,
/// area (shoelace), perimeter, traverse misclosure and Bowditch adjustment.
library;

import 'dart:math' as math;

import '../models.dart';

class SideInfo {
  final double distance;
  final double wcbDeg; // whole circle bearing 0..360, clockwise from north
  const SideInfo(this.distance, this.wcbDeg);
}

/// Distance and whole circle bearing from A to B.
/// WCB = atan2(dE, dN) -> 0 = North, 90 = East.
SideInfo sideOf(SurveyPoint a, SurveyPoint b) {
  final dE = b.e - a.e;
  final dN = b.n - a.n;
  final dist = math.sqrt(dE * dE + dN * dN);
  var deg = math.atan2(dE, dN) * 180 / math.pi;
  if (deg < 0) deg += 360;
  return SideInfo(dist, deg);
}

/// Absolute shoelace area of the point ring, in square meters.
double shoelaceArea(List<SurveyPoint> pts) {
  final r = pts.length >= 3 ? pts : const [];
  if (r.isEmpty) return 0;
  double sum = 0;
  for (int i = 0; i < r.length; i++) {
    final a = r[i];
    final b = r[(i + 1) % r.length];
    sum += a.e * b.n - b.e * a.n;
  }
  return (sum / 2).abs();
}

double perimeter(List<SurveyPoint> pts) {
  final r = pts.length >= 2 ? pts : const [];
  double sum = 0;
  for (int i = 0; i < r.length; i++) {
    sum += sideOf(r[i], r[(i + 1) % r.length]).distance;
  }
  return sum;
}

/// Traverse misclosure: distance between the last point and the first point
/// when the traverse is expected to close (returns 0 for already-closed rings).
double closingErrorOf(List<SurveyPoint> pts) {
  if (pts.length < 3) return 0;
  final first = pts.first;
  final last = pts.last;
  if ((first.e - last.e).abs() < 1e-6 && (first.n - last.n).abs() < 1e-6) {
    return 0; // closed by construction (closing point repeated)
  }
  return sideOf(last, first).distance;
}

class PlanStats {
  final double areaM2;
  final double perimeterM;
  final double closingError;
  final double? precision; // perimeter / misclosure (1 in N)
  const PlanStats(this.areaM2, this.perimeterM, this.closingError, this.precision);
}

PlanStats computeStats(List<SurveyPoint> points) {
  final r = Plan(id: '', instanceId: '', name: '', points: points).ring;
  final area = shoelaceArea(r);
  final per = perimeter(r);
  final err = closingErrorOf(points);
  final prec = err > 1e-9 ? per / err : null;
  return PlanStats(area, per, err, prec);
}

/// Bowditch (compass rule) adjustment for an open coordinate traverse that
/// should close back onto its first point. Returns adjusted copies; points
/// are shifted proportionally to cumulative distance travelled.
List<SurveyPoint> bowditchAdjust(List<SurveyPoint> pts) {
  if (pts.length < 4) return pts;
  final ring = Plan(id: '', instanceId: '', name: '', points: pts).ring;
  if (ring.length < 3) return pts;
  final fixed = ring.first;
  final last = ring.last;
  final dE = fixed.e - last.e; // total easting misclosure
  final dN = fixed.n - last.n;
  if (dE.abs() < 1e-9 && dN.abs() < 1e-9) return pts;
  double total = 0;
  for (int i = 0; i < ring.length - 1; i++) {
    total += sideOf(ring[i], ring[i + 1]).distance;
  }
  if (total <= 0) return pts;
  final out = <SurveyPoint>[fixed];
  double cum = 0;
  for (int i = 1; i < ring.length; i++) {
    cum += sideOf(ring[i - 1], ring[i]).distance;
    final ratio = cum / total;
    out.add(SurveyPoint(
      id: ring[i].id,
      name: ring[i].name,
      e: ring[i].e + dE * ratio,
      n: ring[i].n + dN * ratio,
      el: ring[i].el,
    ));
  }
  // repeat closing point at the fixed start
  out.add(SurveyPoint(
      id: '${fixed.id}-c', name: fixed.name, e: fixed.e, n: fixed.n));
  return out;
}

/// Bearing + distance labels for each boundary side (used by plot view,
/// PDF schedule, DXF/shapefile attribute exports).
class SideLabel {
  final String fromName;
  final String toName;
  final double distance;
  final double wcbDeg;
  const SideLabel(this.fromName, this.toName, this.distance, this.wcbDeg);
}

List<SideLabel> sideLabels(List<SurveyPoint> points) {
  final r = Plan(id: '', instanceId: '', name: '', points: points).ring;
  final out = <SideLabel>[];
  for (int i = 0; i < r.length; i++) {
    final s = sideOf(r[i], r[(i + 1) % r.length]);
    out.add(SideLabel(r[i].name, r[(i + 1) % r.length].name, s.distance, s.wcbDeg));
  }
  return out;
}
