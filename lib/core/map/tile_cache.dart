/// Offline-capable tile provider for flutter_map.
///
/// Every downloaded satellite/street tile (PNG) is cached on disk under
/// <app-support>/tile_cache/<z>/<x>/<y>.png. When the device is offline the
/// map renders fully from the cache for every region previously viewed.
///
/// Pre-cache a working area by simply viewing it once while online; the
/// UTM Finder / Location tab uses this provider for both Esri World Imagery
/// (satellite) and OpenStreetMap (street) layers.
library;

import 'dart:io';
import 'dart:ui' show Codec, ImmutableBuffer;

import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

class CachedTileProvider extends TileProvider {
  final Directory baseDir;
  CachedTileProvider._(this.baseDir);

  /// Async construction: resolves a writable cache directory.
  static Future<CachedTileProvider> create() async {
    final app = await getApplicationSupportDirectory();
    final base = Directory('${app.path}/tile_cache');
    if (!base.existsSync()) base.createSync(recursive: true);
    return CachedTileProvider._(base);
  }

  File _file(int z, int x, int y) => File('${baseDir.path}/$z/$x/$y.png');

  @override
  String getTileUrl(TileCoordinates coordinates, TileLayer options) {
    final url = (options.urlTemplate ?? '')
        .replaceAll('{z}', '${coordinates.z}')
        .replaceAll('{x}', '${coordinates.x}')
        .replaceAll('{y}', '${coordinates.y}')
        .replaceAll('{s}',
            options.subdomains.isNotEmpty ? options.subdomains.first : 'a');
    return url;
  }

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    final f = _file(coordinates.z, coordinates.x, coordinates.y);
    if (f.existsSync()) {
      return FileImage(f);
    }
    return _NetworkCacheImage(
      uri: Uri.parse(getTileUrl(coordinates, options)),
      file: f,
    );
  }
}

/// Network image that writes its bytes into the cache before decoding.
class _NetworkCacheImage extends ImageProvider<_NetworkCacheImage> {
  final Uri uri;
  final File file;

  const _NetworkCacheImage({required this.uri, required this.file});

  @override
  Future<_NetworkCacheImage> obtainKey(
          ImageConfiguration configuration) async =>
      this;

  @override
  ImageStreamCompleter loadImage(
      _NetworkCacheImage key, ImageDecoderCallback decode) {
    return MultiFrameImageStreamCompleter(
      codec: _loadAsync(key, decode),
      scale: 1.0,
    );
  }

  Future<Codec> _loadAsync(
      _NetworkCacheImage key, ImageDecoderCallback decode) async {
    final response =
        await http.get(key.uri).timeout(const Duration(seconds: 15));
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException(
        'Map tile request failed with HTTP ${response.statusCode}.',
        uri: key.uri,
      );
    }
    final bytes = response.bodyBytes;
    try {
      await key.file.parent.create(recursive: true);
      await key.file.writeAsBytes(bytes, flush: true);
    } catch (e) {
      debugPrint('Could not cache map tile: $e');
    }
    return decode(await ImmutableBuffer.fromUint8List(bytes));
  }

  @override
  bool operator ==(Object other) =>
      other is _NetworkCacheImage && other.uri == uri;

  @override
  int get hashCode => uri.hashCode;
}
