import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../core/controller.dart';
import '../core/geo/compute.dart';
import '../core/geo/formats.dart';
import '../core/models.dart';
import 'export_screen.dart';
import 'plot_screen.dart';
import 'utm_screen.dart';

/// Reference sample (closed traverse, PT01 repeated at the end) - matches the
/// classic tutorial plan so new users can try the whole pipeline in seconds.
const List<List<String>> kSampleTraverse = [
  ['PT01', '316979.945', '998986.192'],
  ['PT02', '316996.962', '999008.666'],
  ['PT03', '317024.120', '998986.696'],
  ['PT04', '317007.483', '998964.698'],
  ['PT01', '316979.945', '998986.192'],
];

class _RowCtl {
  final TextEditingController name;
  final TextEditingController e;
  final TextEditingController n;
  _RowCtl(String n, String e, String nn)
      : name = TextEditingController(text: n),
        e = TextEditingController(text: e),
        n = TextEditingController(text: nn);
  void dispose() {
    name.dispose();
    e.dispose();
    n.dispose();
  }
}

class EditorScreen extends StatefulWidget {
  final Plan plan;
  const EditorScreen({super.key, required this.plan});

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  late final TextEditingController _name;
  late final List<_RowCtl> _rows;
  String _mode = 'COORD'; // input mode: COORD | WCB | RB

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.plan.name);
    _rows = widget.plan.points
        .map((p) =>
            _RowCtl(p.name, p.e.toStringAsFixed(3), p.n.toStringAsFixed(3)))
        .toList();
  }

  @override
  void dispose() {
    _name.dispose();
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  List<String> _errors() {
    final errs = <String>[];
    final names = <String>{};
    for (var i = 0; i < _rows.length; i++) {
      final r = _rows[i];
      if (r.name.text.trim().isEmpty)
        errs.add('Row ${i + 1}: point name is empty.');
      if (names.contains(r.name.text.trim().toUpperCase())) {
        errs.add('Row ${i + 1}: duplicate point name "${r.name.text}".');
      }
      names.add(r.name.text.trim().toUpperCase());
      if (double.tryParse(r.e.text.trim()) == null ||
          double.tryParse(r.n.text.trim()) == null) {
        errs.add('Row ${i + 1}: Easting/Northing is not a valid number.');
      }
    }
    final valid = _validPoints();
    if (valid.length < 3) {
      errs.add(
          'At least 3 points are needed to draw a parcel (${valid.length} given).');
    } else if (computeStats(valid).areaM2 == 0) {
      errs.add('Warning: computed area is 0 - check point order.');
    }
    return errs;
  }

  List<SurveyPoint> _validPoints() {
    return _rows
        .where((r) =>
            r.name.text.trim().isNotEmpty &&
            double.tryParse(r.e.text.trim()) != null &&
            double.tryParse(r.n.text.trim()) != null)
        .map((r) => SurveyPoint(
              id: const Uuid().v4(),
              name: r.name.text.trim(),
              e: double.parse(r.e.text.trim()),
              n: double.parse(r.n.text.trim()),
            ))
        .toList();
  }

  Future<void> _save() async {
    final errs = _errors();
    if (errs.any((e) => !e.startsWith('Warning'))) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Errors found'),
          content: Text(errs.join('\n')),
          actions: [
            FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Fix first')),
          ],
        ),
      );
      return;
    }
    widget.plan.name =
        _name.text.trim().isEmpty ? widget.plan.name : _name.text.trim();
    widget.plan.points = _validPoints();
    await context.read<AppController>().savePlan(widget.plan);
  }

  Future<void> _compute() async {
    await _save();
    final p = widget.plan;
    final stats = computeStats(p.points);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Computation result'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _kv('Points', '${p.points.length}'),
            _kv('Area', '${stats.areaM2.toStringAsFixed(2)} m²'),
            _kv('Perimeter', '${stats.perimeterM.toStringAsFixed(2)} m'),
            _kv('Misclosure', '${stats.closingError.toStringAsFixed(3)} m'),
            _kv(
                'Precision',
                stats.precision == null
                    ? 'closed'
                    : '1 in ${stats.precision!.toStringAsFixed(0)}'),
            _kv('Sides', '${p.ring.length}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              widget.plan.points = bowditchAdjust(widget.plan.points);
              Navigator.pop(ctx);
            },
            child: const Text('Bowditch adjust'),
          ),
          FilledButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
        ],
      ),
    );
  }

  static Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child:
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(k),
          Text(v, style: const TextStyle(fontWeight: FontWeight.bold)),
        ]),
      );

  Future<void> _plot() async {
    await _save();
    if (!mounted) return;
    Navigator.push(context,
        MaterialPageRoute(builder: (_) => PlotScreen(plan: widget.plan)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _name,
          decoration: const InputDecoration(
              hintText: 'Plan title', border: InputBorder.none),
          style: const TextStyle(color: Colors.white, fontSize: 18),
          onSubmitted: (_) => _save(),
        ),
        actions: [
          IconButton(
              tooltip: 'UTM Finder',
              icon: const Icon(Icons.public),
              onPressed: () async {
                await _save();
                if (!mounted) return;
                Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => UtmScreen(plan: widget.plan)));
              }),
          IconButton(
              tooltip: 'Save',
              icon: const Icon(Icons.save_outlined),
              onPressed: _save),
        ],
      ),
      body: Column(
        children: [
          // input mode bar
          Container(
            color: Colors.green.shade50,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                _chip('COORD', 'E / N table', Icons.grid_on),
                _chip('WCB', 'Traverse (360°)', Icons.explore),
                _chip('RB', 'Quadrant (N°E)', Icons.explore_outlined),
              ]),
            ),
          ),
          // column headers
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            color: Colors.grey.shade200,
            child: const Row(children: [
              SizedBox(width: 34, child: Text('NO')),
              Expanded(
                  flex: 2,
                  child: Text('POINT',
                      style: TextStyle(fontWeight: FontWeight.bold))),
              Expanded(
                  flex: 3,
                  child: Text('EASTING',
                      style: TextStyle(fontWeight: FontWeight.bold))),
              Expanded(
                  flex: 3,
                  child: Text('NORTHING',
                      style: TextStyle(fontWeight: FontWeight.bold))),
              SizedBox(width: 40),
            ]),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: _rows.length,
              itemBuilder: (_, i) {
                final r = _rows[i];
                return Row(
                  key: ValueKey(i),
                  children: [
                    SizedBox(
                        width: 34,
                        child: Text('${i + 1}', textAlign: TextAlign.center)),
                    Expanded(flex: 2, child: _tf(r.name, 'PT${i + 1}')),
                    Expanded(flex: 3, child: _tf(r.e, '0.000', num: true)),
                    Expanded(flex: 3, child: _tf(r.n, '0.000', num: true)),
                    IconButton(
                      icon: const Icon(Icons.delete_outline, size: 20),
                      onPressed: () => setState(() {
                        r.dispose();
                        _rows.removeAt(i);
                      }),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomAppBar(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            _tb(
                Icons.add,
                'Add',
                () => setState(
                    () => _rows.add(_RowCtl('PT${_rows.length + 1}', '', '')))),
            _tb(Icons.explore, 'Traverse', _traverseDialog),
            _tb(Icons.paste, 'Import', _importDialog),
            _tb(
                Icons.science_outlined,
                'Sample',
                () => setState(() {
                      for (final r in _rows) {
                        r.dispose();
                      }
                      _rows.clear();
                      _rows.addAll(kSampleTraverse
                          .map((t) => _RowCtl(t[0], t[1], t[2])));
                    })),
            _tb(Icons.warning_amber, 'Errors', () async {
              final errs = _errors();
              await showDialog<void>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title:
                      Text(errs.isEmpty ? 'No errors found' : 'Errors found'),
                  content: errs.isEmpty
                      ? const Text(
                          'The coordinate list is ready to compute and plot.')
                      : Text(errs.join('\n')),
                  actions: [
                    FilledButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('OK'))
                  ],
                ),
              );
            }),
            _tb(Icons.calculate, 'Compute', _compute),
            _tb(Icons.draw, 'Plot', _plot),
            _tb(Icons.ios_share, 'Export', () async {
              await _save();
              if (!mounted) return;
              Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => ExportScreen(plan: widget.plan)));
            }),
          ]),
        ),
      ),
    );
  }

  Widget _chip(String id, String label, IconData icon) {
    final active = _mode == id;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        avatar:
            Icon(icon, size: 18, color: active ? Colors.white : Colors.green),
        label: Text(label),
        selected: active,
        onSelected: (_) => setState(() => _mode = id),
        selectedColor: Colors.green,
        labelStyle:
            TextStyle(color: active ? Colors.white : Colors.green.shade900),
      ),
    );
  }

  Widget _tf(TextEditingController ctl, String hint, {bool num = false}) =>
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: TextField(
          controller: ctl,
          inputFormatters: num
              ? [FilteringTextInputFormatter.allow(RegExp(r'[-+0-9.]'))]
              : null,
          keyboardType: num
              ? const TextInputType.numberWithOptions(
                  decimal: true, signed: true)
              : TextInputType.text,
          decoration: InputDecoration(hintText: hint, isDense: true),
        ),
      );

  Widget _tb(IconData icon, String label, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          IconButton(
            onPressed: onTap,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
            visualDensity: VisualDensity.compact,
            icon: Icon(icon, color: Colors.green.shade800),
          ),
          Text(label, style: const TextStyle(fontSize: 10)),
        ]),
      );

  // ---- traverse input (bearing + distance -> coordinates) ----
  Future<void> _traverseDialog() async {
    final startE = TextEditingController(text: '500000');
    final startN = TextEditingController(text: '5000000');
    final lines = <(TextEditingController, TextEditingController)>[
      (TextEditingController(text: '0'), TextEditingController(text: '50'))
    ];
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(_mode == 'RB'
              ? 'Traverse - quadrant bearings'
              : 'Traverse - whole circle bearings'),
          content: SizedBox(
            width: 340,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                Expanded(
                    child: TextField(
                        controller: startE,
                        decoration:
                            const InputDecoration(labelText: 'Start Easting'))),
                const SizedBox(width: 8),
                Expanded(
                    child: TextField(
                        controller: startN,
                        decoration: const InputDecoration(
                            labelText: 'Start Northing'))),
              ]),
              const SizedBox(height: 8),
              ...lines.asMap().entries.map((en) => Row(children: [
                    Expanded(
                        flex: 3,
                        child: TextField(
                            controller: en.value.$1,
                            decoration: InputDecoration(
                                labelText: 'Bearing ${en.key + 1}',
                                hintText:
                                    _mode == 'RB' ? "N 30 15 E" : '45.5'))),
                    const SizedBox(width: 8),
                    Expanded(
                        flex: 2,
                        child: TextField(
                            controller: en.value.$2,
                            decoration:
                                const InputDecoration(labelText: 'Dist (m)'))),
                  ])),
              TextButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Add line'),
                onPressed: () => setDlg(() => lines.add((
                      TextEditingController(text: ''),
                      TextEditingController(text: '')
                    ))),
              ),
            ]),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel')),
            FilledButton(
              child: const Text('Compute points'),
              onPressed: () {
                var pos = [
                  double.tryParse(startE.text) ?? 0,
                  double.tryParse(startN.text) ?? 0
                ];
                final pts = <_RowCtl>[];
                var i = 1;
                for (final (b, d) in lines) {
                  final bearing = _mode == 'RB'
                      ? parseBearing(b.text)
                      : (double.tryParse(b.text));
                  final dist = double.tryParse(d.text);
                  if (bearing == null || dist == null) continue;
                  pos = march(pos, bearing, dist);
                  pts.add(_RowCtl('PT${i.toString().padLeft(2, '0')}',
                      pos[0].toStringAsFixed(3), pos[1].toStringAsFixed(3)));
                  i++;
                }
                if (pts.isNotEmpty) {
                  setState(() => _rows.addAll(pts));
                }
                Navigator.pop(ctx);
              },
            ),
          ],
        ),
      ),
    );
  }

  // ---- paste import (CSV / whitespace / clipboard) ----
  Future<void> _importDialog() async {
    final ctl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Import coordinates'),
        content: SizedBox(
          width: 380,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: ctl,
              maxLines: 8,
              decoration: const InputDecoration(
                  hintText:
                      'PT01, 316979.945, 998986.192\nPT02 316996.962 999008.666\n... (comma / tab / space separated)'),
            ),
            TextButton.icon(
              icon: const Icon(Icons.content_paste),
              label: const Text('Paste from clipboard'),
              onPressed: () async {
                final data = await Clipboard.getData('text/plain');
                if (data?.text != null) ctl.text = data!.text!;
              },
            ),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            child: const Text('Import'),
            onPressed: () {
              final rows = <_RowCtl>[];
              var i = 1;
              for (final line in ctl.text.split('\n')) {
                final parts = line
                    .split(RegExp(r'[,;\t ]+'))
                    .map((s) => s.trim())
                    .where((s) => s.isNotEmpty)
                    .toList();
                if (parts.length < 3) continue;
                final name = RegExp(r'^[A-Za-z]').hasMatch(parts[0])
                    ? parts[0]
                    : 'PT${i.toString().padLeft(2, '0')}';
                final e =
                    parts.length >= 3 ? parts[parts.length - 2] : parts[0];
                final n = parts[parts.length - 1];
                if (double.tryParse(e) == null || double.tryParse(n) == null)
                  continue;
                rows.add(_RowCtl(name, e, n));
                i++;
              }
              if (rows.isNotEmpty) setState(() => _rows.addAll(rows));
              Navigator.pop(ctx);
            },
          ),
        ],
      ),
    );
  }
}
