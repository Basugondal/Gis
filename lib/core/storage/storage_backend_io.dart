import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'storage_backend_base.dart';

StorageBackend createStorageBackend() => _FileStorageBackend();

class _FileStorageBackend implements StorageBackend {
  Future<File> get _file async {
    final directory = await getApplicationSupportDirectory();
    return File(
        '${directory.path}${Platform.pathSeparator}cadastral_plot.json');
  }

  @override
  Future<String?> read() async {
    final file = await _file;
    return await file.exists() ? file.readAsString() : null;
  }

  @override
  Future<void> write(String contents) async {
    final file = await _file;
    await file.writeAsString(contents, flush: true);
  }
}
