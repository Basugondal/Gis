/// AutoCAD DXF (ASCII, R12-compatible) exporter.
///
/// Layers:
///   BOUNDARY - parcel boundary lines
///   POINTS   - survey point markers (circles) + point name text
///   LABELS   - bearing & distance labels on every side
///   TEXT     - plan title
/// Coordinates stay in the plan's CRS (e.g. UTM), so the drawing lands in
/// the right place in AutoCAD / BricsCAD / QGIS.
library;

import '../geo/compute.dart';
import '../geo/formats.dart';
import '../models.dart';

String _fmt(double v) {
  var s = v.toStringAsFixed(4);
  if (s == '-0.0000') s = '0.0000';
  return s;
}

class _DxfBuilder {
  final buf = StringBuffer();

  void pair(int code, String value) {
    buf.write(code);
    buf.write('\n');
    buf.write(value);
    buf.write('\n');
  }

  void line(String layer, double x1, double y1, double x2, double y2) {
    pair(0, 'LINE');
    pair(8, layer);
    pair(10, _fmt(x1));
    pair(20, _fmt(y1));
    pair(30, '0.0');
    pair(11, _fmt(x2));
    pair(21, _fmt(y2));
    pair(31, '0.0');
  }

  void circle(String layer, double x, double y, double r) {
    pair(0, 'CIRCLE');
    pair(8, layer);
    pair(10, _fmt(x));
    pair(20, _fmt(y));
    pair(30, '0.0');
    pair(40, _fmt(r));
  }

  void text(String layer, double x, double y, double h, String s,
      {double rot = 0}) {
    pair(0, 'TEXT');
    pair(8, layer);
    pair(10, _fmt(x));
    pair(20, _fmt(y));
    pair(30, '0.0');
    pair(40, _fmt(h));
    pair(1, s);
    if (rot != 0) pair(50, _fmt(rot));
  }
}

/// Builds a complete DXF document for the plan.
String buildDxf(Plan plan, {String author = ''}) {
  final b = _DxfBuilder();
  final ring = plan.ring;
  final labels = sideLabels(plan.points);

  // ---- HEADER ----
  b.pair(0, 'SECTION');
  b.pair(2, 'HEADER');
  b.pair(9, '\$INSUNITS');
  b.pair(70, '6'); // meters
  b.pair(0, 'ENDSEC');

  // ---- TABLES (layers) ----
  const layers = ['BOUNDARY', 'POINTS', 'LABELS', 'ROAD', 'TEXT'];
  b.pair(0, 'SECTION');
  b.pair(2, 'TABLES');
  b.pair(0, 'TABLE');
  b.pair(2, 'LAYER');
  b.pair(70, '${layers.length}');
  for (final l in layers) {
    b.pair(0, 'LAYER');
    b.pair(2, l);
    b.pair(70, '0');
    b.pair(62, l == 'BOUNDARY' ? '3' : '7'); // 3=green boundary, 7=white
    b.pair(6, 'CONTINUOUS');
  }
  b.pair(0, 'ENDTAB');
  b.pair(0, 'ENDSEC');

  // ---- ENTITIES ----
  b.pair(0, 'SECTION');
  b.pair(2, 'ENTITIES');

  for (int i = 0; i < ring.length; i++) {
    final a = ring[i];
    final c = ring[(i + 1) % ring.length];
    b.line('BOUNDARY', a.e, a.n, c.e, c.n);
  }

  for (final p in ring) {
    b.circle('POINTS', p.e, p.n, 0.5);
    b.text('POINTS', p.e + 1.0, p.n + 1.0, 1.2, p.name);
  }

  for (int i = 0; i < labels.length; i++) {
    final a = ring[i];
    final c = ring[(i + 1) % ring.length];
    final midE = (a.e + c.e) / 2;
    final midN = (a.n + c.n) / 2;
    b.text('LABELS', midE, midN + 1.5, 1.0,
        '${labels[i].distance.toStringAsFixed(2)} m');
    b.text('LABELS', midE, midN - 1.5, 0.8, wcbString(labels[i].wcbDeg));
  }

  // title block text near the southernmost point
  if (ring.isNotEmpty) {
    double minN = ring.first.n;
    double midE = 0;
    for (final p in ring) {
      if (p.n < minN) minN = p.n;
      midE += p.e;
    }
    midE /= ring.length;
    b.text('TEXT', midE, minN - 15, 2.5, plan.name);
    b.text('TEXT', midE, minN - 20, 1.5,
        'Area: ${plan.areaM2.toStringAsFixed(2)} sq.m  Perimeter: ${plan.perimeterM.toStringAsFixed(2)} m  EPSG:${plan.epsg}');
    if (author.isNotEmpty) {
      b.text('TEXT', midE, minN - 25, 1.2, 'Surveyed by $author');
    }
  }

  b.pair(0, 'ENDSEC');
  b.pair(0, 'EOF');
  return b.buf.toString();
}
