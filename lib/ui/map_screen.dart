import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../core/controller.dart';
import '../core/geo/compute.dart';
import '../core/geo/projection.dart' as proj;
import '../core/map/tile_cache.dart';
import '../core/models.dart';
import 'export_screen.dart';
import 'privacy_screen.dart';

class MapScreen extends StatefulWidget {
  final Plan plan;
  const MapScreen({super.key, required this.plan});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  static const _uuid = Uuid();
  final MapController _mapController = MapController();
  TileProvider? _tileProvider;
  bool _satellite = false;
  bool _saving = false;
  bool _tileErrorShown = false;

  static const _satUrl =
      'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';
  static const _streetUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  @override
  void initState() {
    super.initState();
    if (widget.plan.points.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _centerOnPreviouslyAllowedLocation();
      });
    }
    if (kIsWeb) {
      _tileProvider = NetworkTileProvider();
    } else {
      CachedTileProvider.create().then((p) {
        if (mounted) setState(() => _tileProvider = p);
      }, onError: (Object error) {
        if (!mounted) return;
        setState(() => _tileProvider = NetworkTileProvider());
        _showMessage(
            'Offline map cache unavailable ($error); using online tiles.');
      });
    }
  }

  List<LatLng> get _latlngs => _safeLatLngs();

  List<LatLng> _safeLatLngs() {
    try {
      return proj.planToLatLng(widget.plan);
    } catch (_) {
      return const [];
    }
  }

  LatLng get _center {
    if (_latlngs.isEmpty) return const LatLng(9.06, 7.49);
    var lat = 0.0, lon = 0.0;
    for (final l in _latlngs) {
      lat += l.latitude;
      lon += l.longitude;
    }
    return LatLng(lat / _latlngs.length, lon / _latlngs.length);
  }

  Future<void> _centerOnPreviouslyAllowedLocation() async {
    try {
      final hasConsent = await context.read<AppController>().storage.getSetting(
                'location_consent',
              ) ==
          'granted-v1';
      if (!hasConsent) return;
      final permission = await Geolocator.checkPermission();
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        return;
      }
      final position = await Geolocator.getLastKnownPosition();
      if (position != null && mounted) {
        _mapController.move(
          LatLng(position.latitude, position.longitude),
          16,
        );
      }
    } catch (e) {
      debugPrint('Could not auto-center map on last location: $e');
    }
  }

  Future<void> _addMapPoint(TapPosition _, LatLng location) async {
    if (_saving) return;
    try {
      if (widget.plan.points.isEmpty) {
        widget.plan.epsg = proj.utmEpsgForWgs84(
          location.latitude,
          location.longitude,
        );
      }
      final projected = proj.enFromWgs84(
        location.latitude,
        location.longitude,
        widget.plan.epsg,
      );
      widget.plan.points.add(SurveyPoint(
        id: _uuid.v4(),
        name: 'P${widget.plan.points.length + 1}',
        e: projected.x,
        n: projected.y,
      ));
      setState(() {});
      await _savePlan();
    } on ArgumentError catch (e) {
      _showMessage(e.message?.toString() ??
          'This location is outside the supported UTM coverage.');
    } catch (e) {
      _showMessage('Could not save this boundary point: $e');
    }
  }

  Future<bool> _savePlan() async {
    setState(() => _saving = true);
    try {
      await context.read<AppController>().savePlan(widget.plan);
      return true;
    } catch (e) {
      _showMessage('Could not save this survey: $e');
      return false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _undoPoint() async {
    if (widget.plan.points.isEmpty || _saving) return;
    widget.plan.points.removeLast();
    setState(() {});
    if (!await _savePlan()) return;
  }

  Future<void> _clearPoints() async {
    if (widget.plan.points.isEmpty || _saving) return;
    final clear = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear boundary points?'),
        content: const Text('This removes all points from this survey.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep points'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear points'),
          ),
        ],
      ),
    );
    if (clear == true) {
      widget.plan.points.clear();
      setState(() {});
      await _savePlan();
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openExport() async {
    if (widget.plan.points.length < 3) {
      _showMessage('Add at least 3 boundary points before exporting.');
      return;
    }
    if (!await _savePlan()) return;
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ExportScreen(plan: widget.plan),
      ),
    );
  }

  Future<void> _myLocation() async {
    try {
      final storage = context.read<AppController>().storage;
      final hasConsent =
          await storage.getSetting('location_consent') == 'granted-v1';
      if (!mounted) return;
      if (!hasConsent) {
        final accepted = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            icon: const Icon(Icons.my_location, color: Color(0xFF14725A)),
            title: const Text('Use your location?'),
            content: const Text(
              'Smart GeoPlot uses your location when you choose My Location and '
              'may use the last known location to center a new, empty survey '
              'map after you consent. Location is processed on this device '
              'and is not uploaded to a Smart GeoPlot server. The selected map '
              'provider receives requests for the map tiles you view. Read '
              'the privacy details from the home screen.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Not now'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Continue'),
              ),
            ],
          ),
        );
        if (accepted != true || !mounted) return;
      }

      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.deniedForever) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text(
                'Location is blocked. Enable it in your device settings.',
              ),
              action: SnackBarAction(
                label: 'Settings',
                onPressed: () {
                  Geolocator.openAppSettings();
                },
              ),
            ),
          );
        }
        return;
      }
      if (perm == LocationPermission.denied) {
        _showMessage('Location permission was not granted.');
        return;
      }
      if (!hasConsent) {
        await storage.setSetting('location_consent', 'granted-v1');
      }
      final pos = await Geolocator.getCurrentPosition();
      _mapController.move(LatLng(pos.latitude, pos.longitude), 17);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Map centered on your location.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('GPS error: $e')));
      }
    }
  }

  void _zoomBy(double amount) {
    try {
      final camera = _mapController.camera;
      _mapController.move(
        camera.center,
        (camera.zoom + amount).clamp(3.0, 22.0).toDouble(),
      );
    } catch (e) {
      _showMessage('Map is still loading. Try zooming again shortly. ($e)');
    }
  }

  @override
  Widget build(BuildContext context) {
    final stats = computeStats(widget.plan.points);
    final boundary = widget.plan.points.length >= 3
        ? stats.perimeterM
        : _openBoundaryLength();
    final line = _latlngs.length > 1
        ? [..._latlngs, if (_latlngs.length >= 3) _latlngs.first]
        : _latlngs;
    return Scaffold(
      appBar: AppBar(
        title: Text('Map survey - ${widget.plan.name}'),
        actions: [
          IconButton(
            tooltip: 'Privacy information',
            icon: const Icon(Icons.privacy_tip_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const PrivacyScreen(),
              ),
            ),
          ),
          IconButton(
              tooltip:
                  _satellite ? 'Switch to street map' : 'Switch to satellite',
              icon: Icon(_satellite ? Icons.satellite_alt : Icons.map_outlined),
              onPressed: () => setState(() {
                    _satellite = !_satellite;
                    _tileErrorShown = false;
                  })),
        ],
      ),
      body: _tileProvider == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: Stack(
                    children: [
                      FlutterMap(
                        mapController: _mapController,
                        options: MapOptions(
                          initialCenter: _center,
                          initialZoom: _latlngs.isEmpty ? 12 : 17,
                          minZoom: 3,
                          maxZoom: 22,
                          onTap: _addMapPoint,
                        ),
                        children: [
                          TileLayer(
                            urlTemplate: _satellite ? _satUrl : _streetUrl,
                            tileProvider: _tileProvider,
                            maxZoom: 22,
                            maxNativeZoom: _satellite ? 23 : 19,
                            userAgentPackageName: 'com.abdulbasit.terraplot',
                            errorTileCallback: (_, __, ___) {
                              if (_tileErrorShown || !mounted) return;
                              _tileErrorShown = true;
                              _showMessage(
                                'Map tiles are unavailable. Check your internet '
                                'connection or try the other map layer.',
                              );
                            },
                          ),
                          if (_latlngs.length >= 3)
                            PolygonLayer(
                              polygons: [
                                Polygon(
                                  points: _latlngs,
                                  color: Colors.cyanAccent.withOpacity(0.15),
                                  borderColor: Colors.cyanAccent,
                                  borderStrokeWidth: 3,
                                ),
                              ],
                            ),
                          if (line.length >= 2)
                            PolylineLayer(
                              polylines: [
                                Polyline(
                                  points: line,
                                  strokeWidth: 3,
                                  color: Colors.cyanAccent,
                                ),
                              ],
                            ),
                          MarkerLayer(
                            markers: _latlngs.asMap().entries.map((entry) {
                              return Marker(
                                point: entry.value,
                                width: 52,
                                height: 54,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(10),
                                        boxShadow: const [
                                          BoxShadow(
                                            blurRadius: 4,
                                            color: Colors.black26,
                                          ),
                                        ],
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 6, vertical: 2),
                                        child: Text(
                                          'P${entry.key + 1}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const Icon(
                                      Icons.location_on,
                                      color: Colors.deepOrange,
                                      size: 28,
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                          RichAttributionWidget(
                            attributions: [
                              TextSourceAttribution(
                                _satellite
                                    ? 'Esri World Imagery'
                                    : 'OpenStreetMap contributors',
                              ),
                            ],
                          ),
                        ],
                      ),
                      Positioned(
                        top: 10,
                        left: 10,
                        right: 10,
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Text(
                              widget.plan.points.isEmpty
                                  ? 'Use GPS or move to the property, then tap each corner. Map tiles need internet.'
                                  : 'Tap the next corner. Undo removes the last point.',
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 76,
                        right: 12,
                        child: Column(
                          children: [
                            FloatingActionButton.small(
                              heroTag: 'my-location',
                              tooltip: 'Go to my location',
                              onPressed: _myLocation,
                              child: const Icon(Icons.my_location),
                            ),
                            const SizedBox(height: 8),
                            FloatingActionButton.small(
                              heroTag: 'zoom-in',
                              tooltip: 'Zoom in',
                              onPressed: () => _zoomBy(1),
                              child: const Icon(Icons.add),
                            ),
                            const SizedBox(height: 8),
                            FloatingActionButton.small(
                              heroTag: 'zoom-out',
                              tooltip: 'Zoom out',
                              onPressed: () => _zoomBy(-1),
                              child: const Icon(Icons.remove),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          _stat('Corners', '${widget.plan.points.length}'),
                          _stat(
                            'Area',
                            widget.plan.points.length >= 3
                                ? '${stats.areaM2.toStringAsFixed(1)} m²'
                                : 'Add 3+ points',
                          ),
                          _stat(
                            'Boundary',
                            '${boundary.toStringAsFixed(1)} m',
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _saving || widget.plan.points.isEmpty
                                  ? null
                                  : _undoPoint,
                              icon: const Icon(Icons.undo),
                              label: const Text('Undo'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _saving || widget.plan.points.isEmpty
                                  ? null
                                  : _clearPoints,
                              icon: const Icon(Icons.delete_outline),
                              label: const Text('Clear'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed:
                                  _saving || widget.plan.points.length < 3
                                      ? null
                                      : _openExport,
                              icon: const Icon(Icons.download),
                              label: const Text('Create file'),
                            ),
                          ),
                        ],
                      ),
                      if (_saving)
                        const Padding(
                          padding: EdgeInsets.only(top: 4),
                          child: LinearProgressIndicator(),
                        ),
                      const Text(
                        'Map measurements are estimates. Use field-survey equipment for legal boundaries.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 11, color: Colors.black54),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _stat(String label, String value) => Expanded(
        child: Column(
          children: [
            Text(label, style: Theme.of(context).textTheme.labelSmall),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
      );

  double _openBoundaryLength() {
    final points = widget.plan.points;
    var length = 0.0;
    for (var i = 1; i < points.length; i++) {
      length += sideOf(points[i - 1], points[i]).distance;
    }
    return length;
  }
}
