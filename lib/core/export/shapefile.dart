/// GIS Shapefile writer: SHP + SHX + DBF + PRJ for both a polygon layer
/// (the parcel) and a point layer (survey points), zipped together.
///
/// Format references: ESRI Shapefile Technical Description (shp/shx) and
/// dBase III (dbf) table format. All multi-byte values are little-endian
/// except the SHP/SHX record headers and file header words (big-endian).
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../models.dart';

class _Bytes {
  final _b = BytesBuilder();

  void be32(int v) =>
      _b.add([v >> 24 & 0xff, v >> 16 & 0xff, v >> 8 & 0xff, v & 0xff]);
  void le32(int v) =>
      _b.add([v & 0xff, v >> 8 & 0xff, v >> 16 & 0xff, v >> 24 & 0xff]);
  void le16(int v) => _b.add([v & 0xff, v >> 8 & 0xff]);
  void f64(double v) {
    final d = ByteData(8)..setFloat64(0, v, Endian.little);
    _b.add(d.buffer.asUint8List());
  }

  void bytes(List<int> v) => _b.add(v);
  int get length => _b.length;
  Uint8List out() => _b.toBytes();
}

class _Field {
  final String name;
  final String type; // 'C' or 'N'
  final int width;
  final int decimals;
  const _Field(this.name, this.type, this.width, [this.decimals = 0]);
}

class _DbfBuilder {
  final List<_Field> fields;
  final List<Map<String, String>> rows = [];

  _DbfBuilder(this.fields);

  Uint8List build() {
    final recSize = 1 + fields.fold<int>(0, (s, f) => s + f.width);
    final headerSize = 32 + fields.length * 32 + 1;

    final b = _Bytes();
    final now = DateTime.now();
    b.bytes([0x03, now.year % 100, now.month, now.day]); // version + date
    b.le32(rows.length);
    b.le16(headerSize);
    b.le16(recSize);
    b.bytes(List.filled(20, 0)); // reserved

    for (final f in fields) {
      final name = f.name.padRight(11, '\u0000').substring(0, 11);
      b.bytes(ascii.encode(name));
      b.bytes(ascii.encode(f.type));
      b.le32(0); // field data address (unused)
      b.bytes([f.width, f.decimals]);
      b.bytes(List.filled(14, 0));
    }
    b.bytes([0x0D]); // field terminator

    for (final row in rows) {
      final rec = StringBuffer(' ');
      for (final f in fields) {
        var v = row[f.name] ?? '';
        if (v.length > f.width) v = v.substring(0, f.width);
        if (f.type == 'N') {
          rec.write(v.padLeft(f.width));
        } else {
          rec.write(v.padRight(f.width));
        }
      }
      b.bytes(ascii.encode(rec.toString()));
    }
    b.bytes([0x1A]); // EOF
    return b.out();
  }
}

class _Shape {
  final int type;
  final List<(double, double)> points; // single-part ring or single point
  final List<double> box; // xmin, ymin, xmax, ymax
  _Shape(this.type, this.points)
      : box = [
          points.map((p) => p.$1).reduce((a, b) => a < b ? a : b),
          points.map((p) => p.$2).reduce((a, b) => a < b ? a : b),
          points.map((p) => p.$1).reduce((a, b) => a > b ? a : b),
          points.map((p) => p.$2).reduce((a, b) => a > b ? a : b),
        ];
}

Uint8List _shpBytes(int shapeType, List<_Shape> shapes) {
  final b = _Bytes();
  // records first (needed for lengths)
  final recs = <Uint8List>[];
  for (final s in shapes) {
    final r = _Bytes();
    r.le32(s.type); // shape type
    if (shapeType == 5) {
      // polygon
      for (final v in s.box) {
        r.f64(v);
      }
      r.le32(1); // numParts
      r.le32(s.points.length); // numPoints
      r.le32(0); // parts[0]
      for (final p in s.points) {
        r.f64(p.$1);
        r.f64(p.$2);
      }
    } else {
      // point (type 1)
      r.f64(s.points.first.$1);
      r.f64(s.points.first.$2);
    }
    recs.add(r.out());
  }
  final contentWords = recs.fold<int>(0, (s, r) => s + (r.length / 2).ceil());
  final totalWords = 50 + contentWords;

  // header
  b.be32(9994); // file code
  b.bytes(List.filled(20, 0)); // unused
  b.be32(totalWords);
  b.le32(1000); // version
  b.le32(shapeType);
  for (final s in shapes) {
    for (final v in s.box) {
      b.f64(v);
    }
  }
  if (shapes.isEmpty) {
    for (var i = 0; i < 4; i++) {
      b.f64(0);
    }
  }
  for (var i = 0; i < 4; i++) {
    b.f64(0); // Z/M ranges
  }

  // records
  var idx = 0;
  for (final r in recs) {
    idx++;
    final wordLen = (r.length / 2).ceil();
    b.be32(idx);
    b.be32(wordLen);
    b.bytes(r);
    if (r.length.isOdd) b.bytes([0]); // pad to even bytes
  }
  return b.out();
}

Uint8List _shxBytes(int shapeType, List<_Shape> shapes) {
  // Rebuild record lengths identical to _shpBytes
  final recWordLens = <int>[];
  for (final s in shapes) {
    int content;
    if (shapeType == 5) {
      content = 4 + 32 + 4 + 4 + 4 + s.points.length * 16;
    } else {
      content = 4 + 16;
    }
    recWordLens.add(content ~/ 2);
  }
  final totalWords = 50 + recWordLens.fold<int>(0, (a, b) => a + b + 4);

  final b = _Bytes();
  b.be32(9994);
  b.bytes(List.filled(20, 0));
  b.be32(totalWords);
  b.le32(1000);
  b.le32(shapeType);
  for (final s in shapes) {
    for (final v in s.box) {
      b.f64(v);
    }
  }
  if (shapes.isEmpty) {
    for (var i = 0; i < 4; i++) {
      b.f64(0);
    }
  }
  for (var i = 0; i < 4; i++) {
    b.f64(0);
  }
  var offset = 50;
  for (final len in recWordLens) {
    b.be32(offset);
    b.be32(len);
    offset += 4 + len;
  }
  return b.out();
}

/// WKT for WGS84 / UTM zone N or S (used for the .prj file).
String prjWktForEpsg(int epsg) {
  bool south;
  int zone;
  if (epsg >= 32601 && epsg <= 32660) {
    south = false;
    zone = epsg - 32600;
  } else if (epsg >= 32701 && epsg <= 32760) {
    south = true;
    zone = epsg - 32700;
  } else {
    return 'PROJCS["EPSG:$epsg"]'; // placeholder; substitute full WKT from epsg.io
  }
  final cm = zone * 6 - 183;
  return 'PROJCS["WGS 84 / UTM Zone $zone${south ? 'S' : 'N'}",'
      'GEOGCS["GCS_WGS_1984",DATUM["D_WGS_1984",'
      'SPHEROID["WGS_1984",6378137,298.257223563]],'
      'PRIMEM["Greenwich",0],UNIT["Degree",0.0174532925199433]],'
      'PROJECTION["Transverse_Mercator"],'
      'PARAMETER["latitude_of_origin",0],'
      'PARAMETER["central_meridian",$cm],'
      'PARAMETER["scale_factor",0.9996],'
      'PARAMETER["false_easting",500000],'
      'PARAMETER["false_northing",${south ? 10000000 : 0}],'
      'UNIT["Meter",1]]';
}

/// Builds the full shapefile bundle (zipped) for a plan:
/// parcel polygon layer + survey point layer, each with PRJ.
List<int> buildShapefileZip(Plan plan) {
  final ring = plan.ring;
  final archive = Archive();

  // ---- polygon layer ----
  if (ring.length >= 3) {
    // close the ring explicitly (ESRI requires first == last)
    final pts = <(double, double)>[
      for (final p in ring) (p.e, p.n),
      (ring.first.e, ring.first.n),
    ];
    final poly = _Shape(5, pts);
    final shp = _shpBytes(5, [poly]);
    final shx = _shxBytes(5, [poly]);
    final dbf = _DbfBuilder([
      const _Field('PLOT_ID', 'C', 20),
      const _Field('AREA_M2', 'N', 19, 4),
      const _Field('PERIM_M', 'N', 19, 4),
      const _Field('EPSG', 'N', 10, 0),
    ])
      ..rows.add({
        'PLOT_ID': plan.name,
        'AREA_M2': plan.areaM2.toStringAsFixed(4),
        'PERIM_M': plan.perimeterM.toStringAsFixed(4),
        'EPSG': '${plan.epsg}',
      });
    archive.addFile(ArchiveFile('parcel.shp', shp.length, shp));
    archive.addFile(ArchiveFile('parcel.shx', shx.length, shx));
    final d = dbf.build();
    archive.addFile(ArchiveFile('parcel.dbf', d.length, d));
    final prj = utf8.encode(prjWktForEpsg(plan.epsg));
    archive.addFile(ArchiveFile('parcel.prj', prj.length, prj));
  }

  // ---- point layer ----
  if (ring.isNotEmpty) {
    final shapes = <_Shape>[
      for (final p in ring) _Shape(1, [(p.e, p.n)])
    ];
    final shp = _shpBytes(1, shapes);
    final shx = _shxBytes(1, shapes);
    final dbf = _DbfBuilder([
      const _Field('PT_NAME', 'C', 16),
      const _Field('EASTING', 'N', 19, 4),
      const _Field('NORTHING', 'N', 19, 4),
    ])
      ..rows.addAll([
        for (final p in ring)
          {
            'PT_NAME': p.name,
            'EASTING': p.e.toStringAsFixed(4),
            'NORTHING': p.n.toStringAsFixed(4),
          }
      ]);
    archive.addFile(ArchiveFile('points.shp', shp.length, shp));
    archive.addFile(ArchiveFile('points.shx', shx.length, shx));
    final d = dbf.build();
    archive.addFile(ArchiveFile('points.dbf', d.length, d));
    final prj = utf8.encode(prjWktForEpsg(plan.epsg));
    archive.addFile(ArchiveFile('points.prj', prj.length, prj));
  }

  final bytes = ZipEncoder().encode(archive);
  if (bytes == null) {
    throw StateError('Failed to encode shapefile archive.');
  }
  return bytes;
}

/// Writes the zip to [file]; returns the same file for convenience.
File writeShapefileZip(Plan plan, File file) {
  final bytes = buildShapefileZip(plan);
  file.writeAsBytesSync(bytes, flush: true);
  return file;
}
