/// KML, GeoJSON and CSV exporters (for Google Earth, web maps, spreadsheets).
library;

import '../geo/projection.dart';
import '../models.dart';

String buildKml(Plan plan) {
  final ll = plan.ring.map((p) => toWgs84(p.e, p.n, plan.epsg)).toList();
  final buf = StringBuffer()
    ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
    ..writeln('<kml xmlns="http://www.opengis.net/kml/2.2">')
    ..writeln('  <Document>')
    ..writeln('    <name>${_esc(plan.name)}</name>')
    ..writeln('    <Placemark>')
    ..writeln('      <name>${_esc(plan.name)}</name>')
    ..writeln('      <Style><LineStyle><color>ff00ffff</color><width>2</width></LineStyle></Style>');
  if (ll.length >= 3) {
    buf
      ..writeln('      <Polygon><outerBoundaryIs><LinearRing><coordinates>')
      ..write('        ');
    for (final p in ll) {
      buf.write('${p.lon.toStringAsFixed(8)},${p.lat.toStringAsFixed(8)},0 ');
    }
    // close ring
    buf.write(
        '${ll.first.lon.toStringAsFixed(8)},${ll.first.lat.toStringAsFixed(8)},0');
    buf
      ..writeln()
      ..writeln('      </coordinates></LinearRing></outerBoundaryIs></Polygon>');
  }
  buf..writeln('    </Placemark>');
  for (var i = 0; i < ll.length; i++) {
    final p = plan.ring[i];
    buf
      ..writeln('    <Placemark>')
      ..writeln('      <name>${_esc(p.name)}</name>')
      ..writeln('      <Point><coordinates>${ll[i].lon.toStringAsFixed(8)},${ll[i].lat.toStringAsFixed(8)},0</coordinates></Point>')
      ..writeln('    </Placemark>');
  }
  buf
    ..writeln('  </Document>')
    ..writeln('</kml>');
  return buf.toString();
}

String buildGeoJson(Plan plan) {
  final ll = plan.ring.map((p) => toWgs84(p.e, p.n, plan.epsg)).toList();
  final ring = <List<double>>[
    for (final p in ll) [p.lon, p.lat]
  ];
  if (ring.isNotEmpty) {
    ring.add([ring.first[0], ring.first[1]]);
  }
  return '''
{
  "type": "FeatureCollection",
  "crs": { "type": "name", "properties": { "name": "urn:ogc:def:crs:OGC:1.3:CRS84" } },
  "features": [
    {
      "type": "Feature",
      "properties": {
        "plot_id": ${_jstr(plan.id)},
        "name": ${_jstr(plan.name)},
        "epsg": ${plan.epsg},
        "area_m2": ${plan.areaM2.toStringAsFixed(4)},
        "perimeter_m": ${plan.perimeterM.toStringAsFixed(4)}
      },
      "geometry": ${ring.length >= 4 ? '{ "type": "Polygon", "coordinates": [ $ring ] }' : 'null'}
    },
    ${plan.ring.map((p) {
      final w = toWgs84(p.e, p.n, plan.epsg);
      return '{ "type": "Feature", "properties": { "name": ${_jstr(p.name)} }, '
          '"geometry": { "type": "Point", "coordinates": [${w.lon.toStringAsFixed(8)}, ${w.lat.toStringAsFixed(8)}] } }';
    }).join(',\n    ')}
  ]
}
''';
}

String buildCsv(Plan plan) {
  final buf = StringBuffer()..writeln('POINT,EASTING,NORTHING,ELEVATION');
  for (final p in plan.ring) {
    buf.writeln(
        '${p.name},${p.e.toStringAsFixed(3)},${p.n.toStringAsFixed(3)},${p.el ?? ''}');
  }
  return buf.toString();
}

String _esc(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;');

String _jstr(String s) => '"${s.replaceAll('\\', '\\\\').replaceAll('"', '\\"')}"';
