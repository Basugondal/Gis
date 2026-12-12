import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/geo/compute.dart';
import '../core/geo/formats.dart';
import '../core/models.dart';
import 'export_screen.dart';

/// Plan view: the drawn parcel with point markers, bearing & distance labels,
/// grid with coordinate labels, north arrow, scale bar. Pan/zoom via
/// InteractiveViewer, "Fit" resets the view.
class PlotScreen extends StatefulWidget {
  final Plan plan;
  const PlotScreen({super.key, required this.plan});

  @override
  State<PlotScreen> createState() => _PlotScreenState();
}

class _PlotScreenState extends State<PlotScreen> {
  final _vc = TransformationController();
  bool showLabels = true;
  bool showGrid = true;

  @override
  void dispose() {
    _vc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Plot - ${widget.plan.name}'),
        actions: [
          IconButton(
              tooltip: 'Fit',
              icon: const Icon(Icons.fit_screen_outlined),
              onPressed: () => setState(() => _vc.value = Matrix4.identity())),
          IconButton(
              tooltip: 'Toggle labels',
              icon: Icon(showLabels ? Icons.label : Icons.label_outline),
              onPressed: () => setState(() => showLabels = !showLabels)),
          IconButton(
              tooltip: 'Toggle grid',
              icon: Icon(showGrid ? Icons.grid_4x4 : Icons.grid_off),
              onPressed: () => setState(() => showGrid = !showGrid)),
          IconButton(
              tooltip: 'Export',
              icon: const Icon(Icons.ios_share),
              onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => ExportScreen(plan: widget.plan)))),
        ],
      ),
      body: InteractiveViewer(
        transformationController: _vc,
        minScale: 0.2,
        maxScale: 12,
        boundaryMargin: const EdgeInsets.all(500),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: CustomPaint(
            size: const Size(2000, 1400),
            painter: _PlanPainter(
              ring: widget.plan.ring,
              labels: sideLabels(widget.plan.points),
              showLabels: showLabels,
              showGrid: showGrid,
              title: widget.plan.name,
            ),
          ),
        ),
      ),
    );
  }
}

class _PlanPainter extends CustomPainter {
  final List<SurveyPoint> ring;
  final List<SideLabel> labels;
  final bool showLabels;
  final bool showGrid;
  final String title;
  _PlanPainter({
    required this.ring,
    required this.labels,
    required this.showLabels,
    required this.showGrid,
    required this.title,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    const pad = 90.0;

    if (ring.isEmpty) {
      TextPainter(
        text: const TextSpan(
            text: 'No points yet - add points in the editor.',
            style: TextStyle(color: Colors.grey, fontSize: 22)),
        textDirection: TextDirection.ltr,
      )
        ..layout()
        ..paint(canvas, Offset(w / 2 - 190, h / 2));
      return;
    }

    double minE = ring.first.e, maxE = ring.first.e;
    double minN = ring.first.n, maxN = ring.first.n;
    for (final p in ring) {
      minE = math.min(minE, p.e);
      maxE = math.max(maxE, p.e);
      minN = math.min(minN, p.n);
      maxN = math.max(maxN, p.n);
    }
    final dx = math.max(maxE - minE, 1.0);
    final dy = math.max(maxN - minN, 1.0);
    final scale = math.min((w - 2 * pad) / dx, (h - 2 * pad) / dy);
    final cx = (minE + maxE) / 2;
    final cy = (minN + maxN) / 2;
    Offset tp(double e, double n) =>
        Offset(w / 2 + (e - cx) * scale, h / 2 - (n - cy) * scale);

    // ---- grid ----
    double nice(double raw) {
      final k = math.pow(10.0, (math.log(raw) / math.ln10).floor()).toDouble();
      for (final m in [1.0, 2.0, 5.0, 10.0]) {
        if (k * m >= raw) return k * m;
      }
      return k * 10;
    }

    final step = nice(math.max(dx, dy) / 5);
    final grid = Paint()
      ..color = Colors.green.shade200
      ..strokeWidth = 1;
    final lbl = TextStyle(color: Colors.green.shade700, fontSize: 11);
    final lblTp = TextPainter(textDirection: TextDirection.ltr);
    if (showGrid) {
      for (var e = (minE / step).floor() * step; e <= maxE + step; e += step) {
        final x = tp(e, 0).dx;
        if (x < 0 || x > w) continue;
        canvas.drawLine(Offset(x, 0), Offset(x, h), grid);
        lblTp.text = TextSpan(text: e.toStringAsFixed(0), style: lbl);
        lblTp.layout();
        lblTp.paint(canvas, Offset(x + 2, h - 16));
      }
      for (var n = (minN / step).floor() * step; n <= maxN + step; n += step) {
        final y = tp(0, n).dy;
        if (y < 0 || y > h) continue;
        canvas.drawLine(Offset(0, y), Offset(w, y), grid);
        lblTp.text = TextSpan(text: n.toStringAsFixed(0), style: lbl);
        lblTp.layout();
        lblTp.paint(canvas, Offset(4, y - 14));
      }
    }

    // ---- polygon ----
    final path = Path()
      ..addPolygon(ring.map((p) => tp(p.e, p.n)).toList(), true);
    canvas.drawPath(path, Paint()..color = Colors.green.withOpacity(0.12));
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = Colors.green.shade900);

    // ---- points + names ----
    final ptPaint = Paint()..color = Colors.green.shade900;
    for (final p in ring) {
      final o = tp(p.e, p.n);
      canvas.drawCircle(o, 5, ptPaint);
      canvas.drawCircle(
          o,
          8,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = Colors.green.shade900);
      final tp2 = TextPainter(
          text: TextSpan(
              text: p.name,
              style: const TextStyle(
                  color: Colors.black,
                  fontSize: 13,
                  fontWeight: FontWeight.bold)),
          textDirection: TextDirection.ltr)
        ..layout();
      tp2.paint(canvas, o + const Offset(9, -18));
    }

    // ---- side labels (distance + bearing, offset outward) ----
    if (showLabels) {
      final cen = Offset(
          ring.map((p) => p.e).reduce((a, b) => a + b) / ring.length,
          ring.map((p) => p.n).reduce((a, b) => a + b) / ring.length);
      final center = tp(cen.dx, cen.dy);
      for (int i = 0; i < ring.length; i++) {
        final nxt = ring[(i + 1) % ring.length];
        final a = tp(ring[i].e, ring[i].n);
        final b = tp(nxt.e, nxt.n);
        final mid = Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
        var normal = Offset(-(b.dy - a.dy), b.dx - a.dx);
        final len = normal.distance;
        if (len == 0) continue;
        normal /= len;
        if (((mid.dx - center.dx) * normal.dx +
                (mid.dy - center.dy) * normal.dy) <
            0) {
          normal = -normal;
        }
        final dist = labels[i].distance.toStringAsFixed(2);
        final bear = quadrantString(labels[i].wcbDeg);
        final t1 = TextPainter(
            text: TextSpan(
                text: '$dist m',
                style: const TextStyle(
                    color: Colors.black87,
                    fontSize: 13,
                    fontWeight: FontWeight.bold)),
            textDirection: TextDirection.ltr)
          ..layout();
        final t2 = TextPainter(
            text: TextSpan(
                text: bear,
                style: TextStyle(color: Colors.green.shade800, fontSize: 11)),
            textDirection: TextDirection.ltr)
          ..layout();
        t1.paint(canvas, mid + normal * 26 - Offset(t1.width / 2, 0));
        t2.paint(canvas, mid + normal * 26 + Offset(-t2.width / 2, 15));
      }
    }

    // ---- north arrow ----
    final nPen = Paint()
      ..color = Colors.black87
      ..strokeWidth = 2;
    const nx = 60.0, ny = 90.0;
    canvas.drawLine(const Offset(nx, ny), const Offset(nx, ny - 50), nPen);
    canvas.drawLine(
        const Offset(nx, ny - 50), const Offset(nx - 7, ny - 36), nPen);
    canvas.drawLine(
        const Offset(nx, ny - 50), const Offset(nx + 7, ny - 36), nPen);
    final nT = TextPainter(
        text: const TextSpan(
            text: 'N',
            style: TextStyle(
                color: Colors.black87,
                fontSize: 18,
                fontWeight: FontWeight.bold)),
        textDirection: TextDirection.ltr)
      ..layout();
    nT.paint(canvas, const Offset(nx - 6, ny + 6));

    // ---- scale bar ----
    final sbLen = step * scale;
    final sbPen = Paint()
      ..color = Colors.black87
      ..strokeWidth = 3;
    canvas.drawLine(Offset(40, h - 40), Offset(40 + sbLen, h - 40), sbPen);
    canvas.drawLine(Offset(40, h - 46), Offset(40, h - 34), sbPen);
    canvas.drawLine(
        Offset(40 + sbLen, h - 46), Offset(40 + sbLen, h - 34), sbPen);
    final sT = TextPainter(
        text: TextSpan(
            text: '${step.toStringAsFixed(0)} m',
            style: const TextStyle(color: Colors.black87, fontSize: 14)),
        textDirection: TextDirection.ltr)
      ..layout();
    sT.paint(canvas, Offset(40 + sbLen / 2 - sT.width / 2, h - 66));

    // ---- title ----
    final tT = TextPainter(
        text: TextSpan(
            text: title,
            style: const TextStyle(
                color: Colors.black87,
                fontSize: 20,
                fontWeight: FontWeight.bold)),
        textDirection: TextDirection.ltr)
      ..layout();
    tT.paint(canvas, Offset(w / 2 - tT.width / 2, h - 34));
  }

  @override
  bool shouldRepaint(covariant _PlanPainter old) =>
      old.ring != ring ||
      old.showLabels != showLabels ||
      old.showGrid != showGrid;
}
