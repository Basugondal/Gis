import 'storage_backend_base.dart';
import 'package:web/web.dart' as web;

StorageBackend createStorageBackend() => _BrowserStorageBackend();

class _BrowserStorageBackend implements StorageBackend {
  static const _key = 'cadastral_plot_data';

  @override
  Future<String?> read() async => web.window.localStorage.getItem(_key);

  @override
  Future<void> write(String contents) async {
    web.window.localStorage.setItem(_key, contents);
  }
}
