import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

Future<void> deliverExport(
  Uint8List bytes,
  String fileName, {
  required String mimeType,
  required String subject,
}) async {
  final documents = await getApplicationDocumentsDirectory();
  final directory =
      Directory('${documents.path}${Platform.pathSeparator}exports');
  await directory.create(recursive: true);
  final file = File('${directory.path}${Platform.pathSeparator}$fileName');
  await file.writeAsBytes(bytes, flush: true);
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path, mimeType: mimeType)],
      subject: subject,
    ),
  );
}
