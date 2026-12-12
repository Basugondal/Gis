import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../core/cat_file.dart';
import '../core/export/dxf.dart';
import '../core/export/export_delivery.dart';
import '../core/export/misc.dart';
import '../core/export/pdf_plan.dart';
import '../core/export/shapefile.dart';
import '../core/models.dart';
class ExportScreen extends StatefulWidget {
  final Plan plan;
  const ExportScreen({super.key, required this.plan});

  @override
  State<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends State<ExportScreen> {
  bool _busy = false;

  String get _safeName {
    final name = widget.plan.name.replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_');
    return name.isEmpty ? 'survey' : name;
  }

  Future<void> _export(
    String label,
    String ext,
    Future<Uint8List> Function() generate, {
    required String mimeType,
  }) async {
    setState(() => _busy = true);
    try {
      final bytes = await generate();
      await deliverExport(
        bytes,
        '$_safeName.$ext',
        mimeType: mimeType,
        subject: '${widget.plan.name} ($label)',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$label file created and ready to download.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Export failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.plan;
    return Scaffold(
      appBar: AppBar(title: Text('Export - ${p.name}')),
      body: _busy
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(12), children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    '${p.points.length} corners · '
                    '${p.areaM2.toStringAsFixed(1)} m² · '
                    '${p.perimeterM.toStringAsFixed(1)} m boundary\n'
                    'Choose a format to download your property file.',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
              ),
              _card(
                icon: Icons.description,
                color: Colors.red,
                title: 'AutoCAD DXF (.dxf)',
                subtitle:
                    'Layers BOUNDARY / POINTS / LABELS / TEXT in EPSG:${p.epsg}. Opens in AutoCAD, BricsCAD, QGIS.',
                onTap: () => _export(
                  'DXF',
                  'dxf',
                  () async => Uint8List.fromList(utf8.encode(buildDxf(p))),
                  mimeType: 'application/dxf',
                ),
              ),
              _card(
                icon: Icons.layers,
                color: Colors.purple,
                title: 'Shapefile (.shp.zip)',
                subtitle:
                    'parcel.shp/.shx/.dbf/.prj + points.shp/.shx/.dbf/.prj (polygon + point layers, PRJ carries the EPSG).',
                onTap: () => _export(
                  'Shapefile',
                  'shp.zip',
                  () async => Uint8List.fromList(buildShapefileZip(p)),
                  mimeType: 'application/zip',
                ),
              ),
              _card(
                icon: Icons.picture_as_pdf,
                color: Colors.blue,
                title: 'PDF plan sheet (.pdf)',
                subtitle:
                    'A4 landscape plan with grid, north arrow, scale bar, coordinate table, bearing & distance schedule, title block.',
                onTap: () => _export(
                  'PDF',
                  'pdf',
                  () => buildPlanPdf(p),
                  mimeType: 'application/pdf',
                ),
              ),
              _card(
                icon: Icons.flight_takeoff,
                color: Colors.amber,
                title: 'Google Earth KML (.kml)',
                subtitle:
                    'Parcel polygon + placemarks in WGS84 for Google Earth.',
                onTap: () => _export(
                  'KML',
                  'kml',
                  () async => Uint8List.fromList(utf8.encode(buildKml(p))),
                  mimeType: 'application/vnd.google-earth.kml+xml',
                ),
              ),
              _card(
                icon: Icons.data_object,
                color: Colors.teal,
                title: 'GeoJSON (.geojson)',
                subtitle:
                    'Polygon + point features with attributes for web maps / QGIS.',
                onTap: () => _export(
                  'GeoJSON',
                  'geojson',
                  () async => Uint8List.fromList(utf8.encode(buildGeoJson(p))),
                  mimeType: 'application/geo+json',
                ),
              ),
              _card(
                icon: Icons.table_view,
                color: Colors.brown,
                title: 'CSV coordinate list (.csv)',
                subtitle:
                    'POINT, EASTING, NORTHING, ELEVATION - for Excel and reports.',
                onTap: () => _export(
                  'CSV',
                  'csv',
                  () async => Uint8List.fromList(utf8.encode(buildCsv(p))),
                  mimeType: 'text/csv',
                ),
              ),
              _card(
                icon: Icons.folder_special,
                color: Colors.green,
                title: 'CAT plan file (.cat)',
                subtitle:
                    'Portable cadastral file: full plan (CRS + points + stats) for local backup or transfer.',
                onTap: () => _export(
                  'CAT',
                  'cat',
                  () async =>
                      Uint8List.fromList(utf8.encode(CatFile.encode(p))),
                  mimeType: 'application/json',
                ),
              ),
            ]),
    );
  }

  Widget _card(
      {required IconData icon,
      required Color color,
      required String title,
      required String subtitle,
      required VoidCallback onTap}) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 5),
      child: ListTile(
        leading: CircleAvatar(
            backgroundColor: color.withOpacity(0.15),
            child: Icon(icon, color: color)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle),
        isThreeLine: true,
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
