import 'dart:typed_data';

import 'export_delivery_io.dart'
    if (dart.library.html) 'export_delivery_web.dart' as platform;

Future<void> deliverExport(
  Uint8List bytes,
  String fileName, {
  required String mimeType,
  required String subject,
}) =>
    platform.deliverExport(
      bytes,
      fileName,
      mimeType: mimeType,
      subject: subject,
    );
