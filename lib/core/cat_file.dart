/// The portable ".cat" cadastral plan file (a self-describing JSON document).
///
/// A .cat file carries every piece of a survey plan: CRS, points, computed
/// stats and metadata. It is used for importing, exporting, and manually
/// sharing plans between devices.
library;

import 'dart:convert';

import 'models.dart';

class CatFile {
  static const String magic = 'CAT';
  static const int version = 1;

  /// Encode a plan to .cat file content.
  static String encode(Plan plan, {String? author, String? note}) {
    final doc = plan.toDoc();
    doc['fileFormat'] = 'CAT';
    doc['fileVersion'] = version;
    doc['author'] = author ?? '';
    doc['note'] = note ?? '';
    doc['exportedAt'] = DateTime.now().toUtc().toIso8601String();
    return const JsonEncoder.withIndent('  ').convert(doc);
  }

  /// Parse .cat content back into a [Plan]. Assigns a fresh plan id and
  /// point ids when they are missing (restoring into another instance).
  static Plan decode(String content, {required String instanceId}) {
    final doc = jsonDecode(content);
    if (doc is! Map<String, dynamic>) {
      throw const FormatException('Not a valid .cat file');
    }
    if (doc['fileFormat'] != null && doc['fileFormat'] != magic) {
      throw FormatException(
          'Unrecognized file format - expected CAT, got ${doc['fileFormat']}');
    }
    final plan = Plan.fromDoc(doc);
    plan.instanceId = instanceId;
    plan.id = _uuid();
    for (final p in plan.points) {
      if (p.id.isEmpty) p.id = _uuid();
    }
    return plan;
  }

  static String _uuid() {
    // uuid package is imported at app level; keep this file dependency-free
    // by using a timestamp+counter fallback handled by caller in practice.
    return DateTime.now().microsecondsSinceEpoch.toRadixString(36) +
        (idCounter++).toRadixString(36).padLeft(4, '0');
  }

  static int idCounter = 0;
}
