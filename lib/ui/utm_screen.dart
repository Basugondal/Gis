import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/controller.dart';
import '../core/geo/projection.dart' as proj;
import '../core/models.dart';

/// UTM Finder: shows the E/N range of the plan, suggests the best UTM zone /
/// EPSG code (reverse-tested against all 60 zones), offers country shortcuts
/// and applies the chosen CRS to the plan.
class UtmScreen extends StatefulWidget {
  final Plan plan;
  const UtmScreen({super.key, required this.plan});

  @override
  State<UtmScreen> createState() => _UtmScreenState();
}

class _UtmScreenState extends State<UtmScreen> {
  List<proj.UtmSuggestion>? _suggestions;
  String _country = 'Nigeria';

  @override
  void initState() {
    super.initState();
    _compute();
  }

  void _compute() {
    final pts = widget.plan.ring;
    if (pts.isEmpty) {
      setState(() => _suggestions = []);
      return;
    }
    final sugg = proj.suggestUtmZones(pts);
    setState(() => _suggestions = sugg.take(6).toList());
  }

  @override
  Widget build(BuildContext context) {
    final ring = widget.plan.ring;
    double? minE, maxE, minN, maxN;
    for (final p in ring) {
      minE = minE == null || p.e < minE ? p.e : minE;
      maxE = maxE == null || p.e > maxE ? p.e : maxE;
      minN = minN == null || p.n < minN ? p.n : minN;
      maxN = maxN == null || p.n > maxN ? p.n : maxN;
    }
    return Scaffold(
      appBar: AppBar(title: const Text('UTM Finder')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Survey data',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Text('Points: ${ring.length}'),
                  Text('Easting range: ${minE?.toStringAsFixed(2) ?? '-'} to ${maxE?.toStringAsFixed(2) ?? '-'}'),
                  Text('Northing range: ${minN?.toStringAsFixed(2) ?? '-'} to ${maxN?.toStringAsFixed(2) ?? '-'}'),
                  const SizedBox(height: 4),
                  Text('Current CRS: EPSG:${widget.plan.epsg} (${proj.epsgTitle(widget.plan.epsg)})',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Country shortcuts',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  DropdownButton<String>(
                    value: _country,
                    isExpanded: true,
                    items: proj.countryEpsg.keys
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: (v) => setState(() => _country = v ?? _country),
                  ),
                  Wrap(
                    spacing: 8,
                    children: (proj.countryEpsg[_country] ?? [])
                        .map((epsg) => ActionChip(
                              label: Text('EPSG:$epsg'),
                              onPressed: () => _apply(epsg),
                            ))
                        .toList(),
                  ),
                ],
              ),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Suggested UTM zones',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  if (_suggestions == null)
                    const Center(child: CircularProgressIndicator())
                  else if (_suggestions!.isEmpty)
                    const Text(
                        'Add survey points first, then the finder will suggest matching UTM zones.',
                        style: TextStyle(color: Colors.grey))
                  else
                    ..._suggestions!.map((s) => ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            backgroundColor: Colors.green.shade100,
                            child: Text('${s.zone}'),
                          ),
                          title: Text(s.title),
                          subtitle: Text(
                              'fits ${(s.fitRatio * 100).toStringAsFixed(0)}% of points · approx ${s.midLat.toStringAsFixed(2)}°, ${s.midLon.toStringAsFixed(2)}°'),
                          trailing: FilledButton(
                            onPressed: () => _apply(s.epsg),
                            child: const Text('Use'),
                          ),
                        )),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _apply(int epsg) async {
    widget.plan.epsg = epsg;
    await context.read<AppController>().savePlan(widget.plan);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content:
            Text('Plan CRS set to EPSG:$epsg (${proj.epsgTitle(epsg)}).')));
    _compute();
  }
}
