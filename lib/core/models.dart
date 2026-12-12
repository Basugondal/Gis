/// Core data models: work instances (a person can have different instances),
/// survey plans and survey points.
///
/// The same [Plan.toDoc]/[Plan.fromDoc] JSON document format is reused for
/// local persistence and portable ".cat" cadastral files.
library;

import 'dart:convert';

class WorkInstance {
  /// One user can own several instances (workspaces), e.g. "Work",
  /// "Personal", "Client A". Each instance holds its own plans and is an
  /// independent local workspace.
  final String id;
  final String name;
  String description;
  final DateTime createdAt;

  WorkInstance({
    required this.id,
    required this.name,
    this.description = '',
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'createdAt': createdAt.toIso8601String(),
      };

  factory WorkInstance.fromJson(Map<String, dynamic> j) => WorkInstance(
        id: j['id'] as String,
        name: j['name'] as String,
        description: (j['description'] ?? '') as String,
        createdAt: DateTime.parse(j['createdAt'] as String),
      );
}

class SurveyPoint {
  String id;
  String name;
  double e; // Easting
  double n; // Northing
  double? el; // Elevation (optional)

  SurveyPoint({
    required this.id,
    required this.name,
    required this.e,
    required this.n,
    this.el,
  });

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'e': e, 'n': n, 'el': el};

  factory SurveyPoint.fromJson(Map<String, dynamic> j) {
    double d(dynamic v) => v is num ? v.toDouble() : double.parse('$v');
    return SurveyPoint(
      id: (j['id'] ?? '') as String,
      name: (j['name'] ?? '') as String,
      e: d(j['e']),
      n: d(j['n']),
      el: j['el'] == null ? null : d(j['el']),
    );
  }
}

class Plan {
  String id;
  String instanceId;
  String name;
  int epsg; // coordinate reference system, e.g. 32632 = WGS84 / UTM 32N
  List<SurveyPoint> points;
  double areaM2;
  double perimeterM;
  double closingError; // traverse misclosure in meters (0 when closed)
  int revision;
  DateTime updatedAt;

  Plan({
    required this.id,
    required this.instanceId,
    required this.name,
    this.epsg = 32632,
    List<SurveyPoint>? points,
    this.areaM2 = 0,
    this.perimeterM = 0,
    this.closingError = 0,
    this.revision = 1,
    DateTime? updatedAt,
  })  : points = points ?? [],
        updatedAt = updatedAt ?? DateTime.now().toUtc();

  /// Ring of points for area/perimeter: drops a duplicated closing point.
  List<SurveyPoint> get ring {
    if (points.length < 2) return points;
    final first = points.first, last = points.last;
    final sameName =
        first.name.trim().toUpperCase() == last.name.trim().toUpperCase();
    final samePos =
        (first.e - last.e).abs() < 1e-6 && (first.n - last.n).abs() < 1e-6;
    return (sameName || samePos)
        ? points.sublist(0, points.length - 1)
        : points;
  }

  Map<String, dynamic> toDoc() => {
        'format': 'CAT',
        'version': 1,
        'id': id,
        'instanceId': instanceId,
        'name': name,
        'epsg': epsg,
        'points': points.map((p) => p.toJson()).toList(),
        'area': areaM2,
        'perimeter': perimeterM,
        'closingError': closingError,
        'revision': revision,
        'deleted': false,
        'updatedAt': updatedAtIso,
      };

  factory Plan.fromDoc(Map<String, dynamic> j) => Plan(
        id: j['id'] as String,
        instanceId: (j['instanceId'] ?? '') as String,
        name: (j['name'] ?? 'Plan') as String,
        epsg: j['epsg'] is int ? j['epsg'] as int : int.parse('${j['epsg']}'),
        points: (j['points'] as List? ?? [])
            .map((p) => SurveyPoint.fromJson(Map<String, dynamic>.from(p)))
            .toList(),
        areaM2: _d(j['area']),
        perimeterM: _d(j['perimeter']),
        closingError: _d(j['closingError']),
        revision: j['revision'] is num ? (j['revision'] as num).toInt() : 1,
        updatedAt: DateTime.parse(
            (j['updatedAt'] as String?) ?? DateTime.now().toIso8601String()),
      );

  static double _d(dynamic v) =>
      v == null ? 0 : (v is num ? v.toDouble() : double.parse('$v'));

  String get updatedAtIso => updatedAt.toUtc().toIso8601String();

  Plan clone() =>
      Plan.fromDoc(jsonDecode(jsonEncode(toDoc())) as Map<String, dynamic>);
}
