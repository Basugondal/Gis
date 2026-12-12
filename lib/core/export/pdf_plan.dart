/// Professional PDF plan sheet exporter (A4 landscape).
///
/// Layout: header (plan name, CRS, date) / plot drawing with grid, north
/// arrow and scale bar + point labels / right column with coordinate table +
/// bearing & distance schedule / footer title block (area, perimeter,
/// surveyor, signature line).
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../geo/compute.dart';
import '../geo/formats.dart';
import '../models.dart';

const _plotW = 470.0;
const _plotH = 360.0;
const _pad = 26.0;

class _PlotTransform {
  final double Function(double e) px;
  final double Function(double n) py;
  final double scale;
  final double gridStep;
  const _PlotTransform(this.px, this.py, this.scale, this.gridStep);
}

_PlotTransform _makeTransform(List<SurveyPoint> ring, double w, double h) {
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
  final scale = math.min((w - 2 * _pad) / dx, (h - 2 * _pad) / dy);

  double niceStep(double raw) {
    if (raw <= 0) return 1;
    final k = math.pow(10.0, (math.log(raw) / math.ln10).floor()).toDouble();
    for (final m in [1.0, 2.0, 5.0, 10.0]) {
      if (k * m >= raw) return k * m;
    }
    return k * 10;
  }

  final gridStep = niceStep(math.max(dx, dy) / 4);
  final cx = (minE + maxE) / 2;
  final cy = (minN + maxN) / 2;
  return _PlotTransform(
    (e) => w / 2 + (e - cx) * scale,
    (n) => h / 2 - (n - cy) * scale,
    scale,
    gridStep,
  );
}

Future<Uint8List> buildPlanPdf(Plan plan, {String surveyor = ''}) async {
  final doc = pw.Document();
  final ring = plan.ring;
  final labels = sideLabels(plan.points);

  final t = ring.isEmpty ? null : _makeTransform(ring, _plotW, _plotH);

  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4.landscape,
      margin: const pw.EdgeInsets.all(24),
      build: (ctx) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          // ---------- header ----------
          pw.Container(
            width: double.infinity,
            decoration: pw.BoxDecoration(border: pw.Border.all(width: 1.2)),
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('SURVEY PLAN - ${plan.name}',
                    style: pw.TextStyle(
                        fontSize: 15, fontWeight: pw.FontWeight.bold)),
                pw.Text(
                    'CRS: EPSG:${plan.epsg}   Date: '
                    '${DateTime.now().toLocal().toString().substring(0, 10)}',
                    style: const pw.TextStyle(fontSize: 10)),
              ],
            ),
          ),
          pw.SizedBox(height: 6),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // ---------- plot drawing ----------
              pw.Container(
                width: _plotW,
                height: _plotH,
                decoration: pw.BoxDecoration(border: pw.Border.all()),
                child: pw.Stack(children: [
                  pw.CustomPaint(
                    size: const PdfPoint(_plotW, _plotH),
                    painter: (canvas, size) {
                      if (t == null) return;
                      // ---- grid ----
                      if (true) {
                        canvas.setColor(PdfColors.blueGrey300);
                        final eStart =
                            (ring.first.e / t.gridStep).floor() * t.gridStep -
                                2 * t.gridStep;
                        for (var e = eStart;; e += t.gridStep) {
                          final x = t.px(e);
                          if (x > _plotW - 2) break;
                          if (x > 2) canvas.drawLine(x, 2, x, _plotH - 2);
                        }
                        final nStart =
                            (ring.first.n / t.gridStep).floor() * t.gridStep -
                                2 * t.gridStep;
                        for (var n = nStart;; n += t.gridStep) {
                          final y = t.py(n);
                          if (y < 2) break;
                          if (y < _plotH - 2)
                            canvas.drawLine(2, y, _plotW - 2, y);
                        }
                        canvas.strokePath();
                      }
                      // ---- polygon ----
                      canvas.setColor(PdfColors.black);
                      for (int i = 0; i < ring.length; i++) {
                        final a = ring[i];
                        final b = ring[(i + 1) % ring.length];
                        canvas.drawLine(
                            t.px(a.e), t.py(a.n), t.px(b.e), t.py(b.n));
                      }
                      canvas.strokePath();
                      // ---- points (filled circles) ----
                      canvas.setColor(PdfColors.black);
                      for (final p in ring) {
                        final x = t.px(p.e), y = t.py(p.n);
                        canvas.drawEllipse(x - 1.8, y - 1.8, 1.8, 1.8);
                      }
                      canvas.fillPath();
                      // ---- north arrow (top-right) ----
                      canvas.setColor(PdfColors.black);
                      const nx = _plotW - 30.0, ny = 36.0;
                      canvas.drawLine(nx, ny, nx, ny - 24);
                      canvas.drawLine(nx, ny - 24, nx - 4, ny - 16);
                      canvas.drawLine(nx, ny - 24, nx + 4, ny - 16);
                      canvas.strokePath();
                      // ---- scale bar (bottom-left) ----
                      final sbLen = t.gridStep * t.scale;
                      canvas.setColor(PdfColors.black);
                      canvas.drawLine(14, _plotH - 16, 14 + sbLen, _plotH - 16);
                      canvas.drawLine(14, _plotH - 20, 14, _plotH - 12);
                      canvas.drawLine(
                          14 + sbLen, _plotH - 20, 14 + sbLen, _plotH - 12);
                      canvas.strokePath();
                    },
                  ),
                  if (t != null)
                    ...ring.map((p) {
                      return pw.Positioned(
                        left: t.px(p.e) + 3,
                        top: t.py(p.n) - 12,
                        child: pw.Text(p.name,
                            style: const pw.TextStyle(fontSize: 6)),
                      );
                    }),
                ]),
              ),
              pw.SizedBox(width: 8),
              // ---------- schedules ----------
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('COORDINATE SCHEDULE',
                        style: pw.TextStyle(
                            fontSize: 9, fontWeight: pw.FontWeight.bold)),
                    pw.TableHelper.fromTextArray(
                      headerStyle: pw.TextStyle(
                          fontSize: 7, fontWeight: pw.FontWeight.bold),
                      cellStyle: const pw.TextStyle(fontSize: 7),
                      headers: ['PT', 'EASTING', 'NORTHING'],
                      data: [
                        for (final p in ring)
                          [
                            p.name,
                            p.e.toStringAsFixed(3),
                            p.n.toStringAsFixed(3)
                          ]
                      ],
                      border: pw.TableBorder.all(width: 0.4),
                      headerDecoration:
                          const pw.BoxDecoration(color: PdfColors.grey200),
                    ),
                    pw.SizedBox(height: 8),
                    pw.Text('BEARING & DISTANCE SCHEDULE',
                        style: pw.TextStyle(
                            fontSize: 9, fontWeight: pw.FontWeight.bold)),
                    pw.TableHelper.fromTextArray(
                      headerStyle: pw.TextStyle(
                          fontSize: 7, fontWeight: pw.FontWeight.bold),
                      cellStyle: const pw.TextStyle(fontSize: 7),
                      headers: ['FROM-TO', 'WCB', 'QUADRANT', 'DIST (m)'],
                      data: [
                        for (final l in labels)
                          [
                            '${l.fromName}-${l.toName}',
                            wcbString(l.wcbDeg),
                            quadrantString(l.wcbDeg),
                            l.distance.toStringAsFixed(2)
                          ]
                      ],
                      border: pw.TableBorder.all(width: 0.4),
                      headerDecoration:
                          const pw.BoxDecoration(color: PdfColors.grey200),
                    ),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 6),
          // ---------- title block ----------
          pw.Container(
            width: double.infinity,
            decoration: pw.BoxDecoration(border: pw.Border.all(width: 1.2)),
            padding: const pw.EdgeInsets.all(8),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                _tb('PLOT NAME', plan.name),
                _tb('AREA', '${plan.areaM2.toStringAsFixed(2)} m2'),
                _tb('PERIMETER', '${plan.perimeterM.toStringAsFixed(2)} m'),
                _tb('MISCLOSURE', '${plan.closingError.toStringAsFixed(3)} m'),
                _tb('SURVEYOR', surveyor.isEmpty ? '______' : surveyor),
                _tb('SIGNATURE', '______'),
              ],
            ),
          ),
        ],
      ),
    ),
  );
  return doc.save();
}

pw.Widget _tb(String label, String value) => pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(label,
            style: pw.TextStyle(fontSize: 7, color: PdfColors.blueGrey700)),
        pw.Text(value,
            style: const pw.TextStyle(fontSize: 9),
            overflow: pw.TextOverflow.clip),
      ],
    );
