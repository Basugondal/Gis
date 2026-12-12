import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/controller.dart';
import '../core/models.dart';
import 'editor_screen.dart';
import 'map_screen.dart';
import 'privacy_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final totalArea = controller.plans.fold<double>(
      0,
      (total, plan) => total + plan.areaM2,
    );

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Entrance(
                    child: _topBar(context, controller),
                  ),
                  const SizedBox(height: 20),
                  _Entrance(
                    delay: const Duration(milliseconds: 90),
                    child: _hero(context, controller),
                  ),
                  const SizedBox(height: 16),
                  _Entrance(
                    delay: const Duration(milliseconds: 170),
                    child: Row(
                      children: [
                        _MetricCard(
                          label: 'Surveys',
                          value: '${controller.plans.length}',
                          icon: Icons.folder_copy_outlined,
                          color: const Color(0xFF14725A),
                        ),
                        const SizedBox(width: 10),
                        _MetricCard(
                          label: 'Total area',
                          value: _formatArea(totalArea),
                          icon: Icons.square_foot,
                          color: const Color(0xFFB27928),
                        ),
                        const SizedBox(width: 10),
                        _MetricCard(
                          label: 'Saved here',
                          value: 'On device',
                          icon: Icons.verified_user_outlined,
                          color: const Color(0xFF546E7A),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 26),
                  _sectionHeading(
                    context,
                    title: 'Recent surveys',
                    subtitle: controller.plans.isEmpty
                        ? 'Your property projects will live here'
                        : 'Tap a survey to continue mapping',
                    trailing: controller.plans.isEmpty
                        ? null
                        : Text(
                            '${controller.plans.length}',
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                  const SizedBox(height: 12),
                  if (controller.plans.isEmpty)
                    _Entrance(
                      delay: const Duration(milliseconds: 240),
                      child: _emptyState(context),
                    )
                  else
                    ...controller.plans.asMap().entries.map(
                          (entry) => _Entrance(
                            delay: Duration(
                              milliseconds: 220 + entry.key * 65,
                            ),
                            child: _surveyCard(
                              context,
                              controller,
                              entry.value,
                            ),
                          ),
                        ),
                  const SizedBox(height: 24),
                  _sectionHeading(
                    context,
                    title: 'A simple field workflow',
                    subtitle: 'From map to a file you can share',
                  ),
                  const SizedBox(height: 12),
                  _workflowCard(context),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _topBar(BuildContext context, AppController controller) {
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: Image.asset(
            'assets/icon/app_icon.png',
            width: 48,
            height: 48,
            fit: BoxFit.cover,
            semanticLabel: 'Smart GeoPlot app icon',
          ),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'TERRAPLOT',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.2,
                      color: const Color(0xFF173F35),
                    ),
              ),
              Text(
                controller.currentInstance?.name ?? 'Your survey workspace',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: const Color(0xFF6D7B74),
                    ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Import a survey file',
          onPressed: () => _importCat(context, controller),
          icon: const Icon(Icons.file_upload_outlined),
        ),
        IconButton(
          tooltip: 'Privacy & permissions',
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const PrivacyScreen()),
          ),
          icon: const Icon(Icons.privacy_tip_outlined),
        ),
        IconButton.filledTonal(
          tooltip: 'Switch workspace',
          onPressed: () => _manageInstances(context, controller),
          icon: const Icon(Icons.workspaces_outline),
        ),
      ],
    );
  }

  Widget _hero(BuildContext context, AppController controller) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Stack(
        children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF123D35), Color(0xFF176B54)],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: CustomPaint(painter: _SurveyLinesPainter()),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 23, 22, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.13),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.explore_outlined,
                            size: 15, color: Color(0xFFF0C77B)),
                        SizedBox(width: 6),
                        Text(
                          'PROPERTY SURVEY STUDIO',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 17),
                Text(
                  'Your property,\nbeautifully mapped.',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        color: Colors.white,
                        height: 1.08,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Mark each corner. Get area, boundary length and a ready-to-share plan.',
                  style: TextStyle(
                    color: Color(0xFFD8E9E1),
                    height: 1.45,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFF0C77B),
                      foregroundColor: const Color(0xFF173F35),
                      minimumSize: const Size.fromHeight(54),
                    ),
                    onPressed: () => _newMapSurvey(context, controller),
                    icon: const Icon(Icons.add_location_alt_outlined),
                    label: const Text(
                      'Start a map survey',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                Center(
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () => _newPlanDialog(context, controller),
                    icon:
                        const Icon(Icons.edit_location_alt_outlined, size: 17),
                    label: const Text('Enter coordinates instead'),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            top: -50,
            right: -54,
            child: Container(
              width: 180,
              height: 180,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                    color: Colors.white.withOpacity(0.07), width: 1.5),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 23, 20, 21),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE5ECE7)),
      ),
      child: Column(
        children: [
          Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              color: const Color(0xFFEAF4EF),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(
              Icons.polyline_rounded,
              size: 31,
              color: Color(0xFF14725A),
            ),
          ),
          const SizedBox(height: 13),
          Text(
            'A fresh plot starts with one tap',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF173F35),
                ),
          ),
          const SizedBox(height: 5),
          const Text(
            'Your saved surveys stay on this device. Open the map to place your first boundary point.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF6D7B74), height: 1.45),
          ),
        ],
      ),
    );
  }

  Widget _surveyCard(
    BuildContext context,
    AppController controller,
    Plan plan,
  ) {
    final hasBoundary = plan.points.length >= 3;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => _openMap(context, plan),
          child: Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE5ECE7)),
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFEAF4EF), Color(0xFFF3F5E9)],
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Icons.map_outlined,
                    color: Color(0xFF14725A),
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        plan.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF173F35),
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${plan.points.length} corners  ·  '
                        '${hasBoundary ? _formatArea(plan.areaM2) : 'Add points to measure'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF738078),
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        _relativeDate(plan.updatedAt),
                        style: const TextStyle(
                          color: Color(0xFF98A39C),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Survey actions',
                  onSelected: (action) =>
                      _onMenu(context, controller, plan, action),
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'map',
                      child: ListTile(
                        leading: Icon(Icons.map_outlined),
                        title: Text('Continue on map'),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                    PopupMenuItem(
                      value: 'open',
                      child: ListTile(
                        leading: Icon(Icons.edit_outlined),
                        title: Text('Edit coordinates'),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                    PopupMenuItem(
                      value: 'rename',
                      child: ListTile(
                        leading: Icon(Icons.drive_file_rename_outline),
                        title: Text('Rename'),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      child: ListTile(
                        leading: Icon(Icons.delete_outline),
                        title: Text('Delete'),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ],
                ),
                const Icon(Icons.chevron_right, color: Color(0xFF9AA69F)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _workflowCard(BuildContext context) {
    const steps = [
      (Icons.my_location_outlined, 'Find', 'Go to your property'),
      (Icons.add_location_alt_outlined, 'Mark', 'Tap each corner'),
      (Icons.file_download_outlined, 'Export', 'Save your plan'),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 17, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: const Color(0xFFE5ECE7)),
      ),
      child: Row(
        children: [
          for (var index = 0; index < steps.length; index++) ...[
            if (index > 0)
              const Expanded(
                child: Divider(height: 1, color: Color(0xFFDCE7E0)),
              ),
            Expanded(
              flex: 3,
              child: Column(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF4EF),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(steps[index].$1,
                        color: const Color(0xFF14725A), size: 20),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    steps[index].$2,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF173F35),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    steps[index].$3,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 10,
                      color: Color(0xFF738078),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _sectionHeading(
    BuildContext context, {
    required String title,
    required String subtitle,
    Widget? trailing,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: const Color(0xFF173F35),
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: const TextStyle(
                  color: Color(0xFF738078),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        if (trailing != null) trailing,
      ],
    );
  }

  static Future<void> _newMapSurvey(
    BuildContext context,
    AppController controller,
  ) async {
    final name = TextEditingController(text: 'Property survey');
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Start a property survey'),
        content: TextField(
          controller: name,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Survey name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Open map'),
          ),
        ],
      ),
    );
    if (ok == true && name.text.trim().isNotEmpty) {
      try {
        final plan = await controller.newPlan(name.text.trim());
        if (context.mounted) await _openMap(context, plan);
      } catch (error) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not start survey: $error')),
          );
        }
      }
    }
    name.dispose();
  }

  static Future<void> _openMap(BuildContext context, Plan plan) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => MapScreen(plan: plan)),
    );
  }

  static Future<void> _newPlanDialog(
    BuildContext context,
    AppController controller,
  ) async {
    final name = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Enter a survey manually'),
        content: TextField(
          controller: name,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Survey name',
            hintText: 'e.g. North field',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (ok == true && name.text.trim().isNotEmpty) {
      try {
        final plan = await controller.newPlan(name.text.trim());
        if (context.mounted) {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => EditorScreen(plan: plan)),
          );
        }
      } catch (error) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not start survey: $error')),
          );
        }
      }
    }
    name.dispose();
  }

  static Future<void> _importCat(
    BuildContext context,
    AppController controller,
  ) async {
    final files = await FilePicker.pickFiles(
      type: FileType.any,
    );
    if (files.isEmpty) return;
    try {
      final content = String.fromCharCodes(await files.single.readAsBytes());
      final plan = await controller.importCatFile(content);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content:
                Text('Imported "${plan.name}" (${plan.points.length} points)'),
          ),
        );
        await _openMap(context, plan);
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Import failed: $error')),
        );
      }
    }
  }

  static Future<void> _onMenu(
    BuildContext context,
    AppController controller,
    Plan plan,
    String action,
  ) async {
    switch (action) {
      case 'map':
        await _openMap(context, plan);
        break;
      case 'open':
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => EditorScreen(plan: plan)),
        );
        break;
      case 'rename':
        final name = TextEditingController(text: plan.name);
        final ok = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Rename survey'),
            content: TextField(
              controller: name,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Save'),
              ),
            ],
          ),
        );
        if (ok == true && name.text.trim().isNotEmpty) {
          try {
            await controller.renamePlan(plan, name.text.trim());
          } catch (error) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Could not rename survey: $error')),
              );
            }
          }
        }
        name.dispose();
        break;
      case 'delete':
        final ok = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('Delete "${plan.name}"?'),
            content: const Text(
              'This survey will be removed from this device.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Delete'),
              ),
            ],
          ),
        );
        if (ok == true) {
          try {
            await controller.deletePlan(plan);
          } catch (error) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Could not delete survey: $error')),
              );
            }
          }
        }
        break;
    }
  }

  static Future<void> _manageInstances(
    BuildContext context,
    AppController controller,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your workspaces',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Keep different properties and clients organized.',
                  style: TextStyle(color: Color(0xFF738078)),
                ),
                const SizedBox(height: 8),
                ...controller.instances.map(
                  (instance) => ListTile(
                    leading: Icon(
                      instance.id == controller.currentInstance?.id
                          ? Icons.check_circle
                          : Icons.circle_outlined,
                      color: const Color(0xFF14725A),
                    ),
                    title: Text(instance.name),
                    subtitle: Text(
                      instance.description.isEmpty
                          ? 'Local workspace'
                          : instance.description,
                    ),
                    trailing: controller.instances.length > 1
                        ? IconButton(
                            tooltip: 'Delete workspace',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () async {
                              await controller.deleteInstance(instance.id);
                              setSheetState(() {});
                            },
                          )
                        : null,
                    onTap: () async {
                      await controller.switchInstance(instance.id);
                      if (context.mounted) Navigator.pop(context);
                    },
                  ),
                ),
                const Divider(),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.add),
                    label: const Text('Create workspace'),
                    onPressed: () async {
                      final name = TextEditingController();
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('New workspace'),
                          content: TextField(
                            controller: name,
                            autofocus: true,
                            textCapitalization: TextCapitalization.words,
                            decoration:
                                const InputDecoration(labelText: 'Name'),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context, false),
                              child: const Text('Cancel'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(context, true),
                              child: const Text('Create'),
                            ),
                          ],
                        ),
                      );
                      if (ok == true && name.text.trim().isNotEmpty) {
                        await controller.createInstance(name.text.trim(), '');
                        setSheetState(() {});
                      }
                      name.dispose();
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _formatArea(double area) {
    if (area >= 10000) return '${(area / 10000).toStringAsFixed(2)} ha';
    return '${area.toStringAsFixed(0)} m²';
  }

  static String _relativeDate(DateTime date) {
    final age = DateTime.now().difference(date.toLocal());
    if (age.inMinutes < 1) return 'Just now';
    if (age.inHours < 1) return '${age.inMinutes} min ago';
    if (age.inDays < 1) return '${age.inHours} hr ago';
    if (age.inDays == 1) return 'Yesterday';
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        constraints: const BoxConstraints(minHeight: 94),
        padding: const EdgeInsets.fromLTRB(11, 12, 8, 11),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE5ECE7)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(height: 8),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              child: Text(
                value,
                key: ValueKey(value),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF173F35),
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFF738078),
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Entrance extends StatefulWidget {
  const _Entrance({
    required this.child,
    this.delay = Duration.zero,
  });

  final Widget child;
  final Duration delay;

  @override
  State<_Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<_Entrance> {
  Timer? _timer;
  late bool _visible;

  @override
  void initState() {
    super.initState();
    _scheduleEntrance();
  }

  @override
  void didUpdateWidget(covariant _Entrance oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.delay != widget.delay) _scheduleEntrance();
  }

  void _scheduleEntrance() {
    _timer?.cancel();
    _visible = widget.delay == Duration.zero;
    if (!_visible) {
      _timer = Timer(widget.delay, () {
        if (mounted) setState(() => _visible = true);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return widget.child;
    return AnimatedOpacity(
      opacity: _visible ? 1 : 0,
      duration: const Duration(milliseconds: 460),
      curve: Curves.easeOutCubic,
      child: AnimatedSlide(
        offset: _visible ? Offset.zero : const Offset(0, 0.06),
        duration: const Duration(milliseconds: 460),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

class _SurveyLinesPainter extends CustomPainter {
  const _SurveyLinesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withOpacity(0.075)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final path = Path()
      ..moveTo(size.width * 0.66, 0)
      ..lineTo(size.width * 0.98, size.height * 0.32)
      ..lineTo(size.width * 0.83, size.height * 0.88)
      ..lineTo(size.width * 0.53, size.height * 0.72)
      ..close();
    canvas.drawPath(path, paint);
    for (final point in [
      Offset(size.width * 0.66, 0),
      Offset(size.width * 0.98, size.height * 0.32),
      Offset(size.width * 0.83, size.height * 0.88),
      Offset(size.width * 0.53, size.height * 0.72),
    ]) {
      canvas.drawCircle(point, 4, paint..style = PaintingStyle.fill);
      paint.style = PaintingStyle.stroke;
    }
  }

  @override
  bool shouldRepaint(covariant _SurveyLinesPainter oldDelegate) => false;
}
