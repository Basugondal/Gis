import 'package:flutter/material.dart';

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy & permissions')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          _PrivacySection(
            icon: Icons.storage_outlined,
            title: 'Your survey data',
            body:
                'Plans and boundary points are stored locally on this device. '
                'Smart GeoPlot has no account, analytics, advertising SDK, backend, '
                'or automatic survey sync. Exporting or sharing a file happens '
                'only after you choose an export action.',
          ),
          _PrivacySection(
            icon: Icons.my_location_outlined,
            title: 'Location permission',
            body: 'Location is optional. Smart GeoPlot asks for permission only '
                'after you agree to the in-app explanation. If allowed, '
                'location is used in the foreground when you choose My '
                'Location and may be used to center a new, empty survey map '
                'using the last known location. It is not collected in the '
                'background.',
          ),
          _PrivacySection(
            icon: Icons.map_outlined,
            title: 'Online map providers',
            body:
                'Street maps use OpenStreetMap tiles; satellite maps use Esri '
                'World Imagery. To display the area you view, the selected '
                'provider receives map-tile requests and may receive your IP '
                'address and information about the requested map area. Their '
                'own privacy terms apply. Survey plans are not uploaded to a '
                'Smart GeoPlot server.',
          ),
          _PrivacySection(
            icon: Icons.delete_outline,
            title: 'Deleting your data',
            body:
                'Delete surveys or workspaces in the app. Uninstalling the app '
                'removes its private app data. In a browser, clear the site’s '
                'storage to remove locally saved surveys.',
          ),
          _PrivacySection(
            icon: Icons.contact_support_outlined,
            title: 'Contact',
            body: 'Abdul Basit · abdulbasitsto@gmail.com',
          ),
          SizedBox(height: 8),
          Text(
            'Privacy policy draft · 9 December 2026. A publicly hosted HTTPS '
            'copy must be published before submitting to Google Play.',
            style: TextStyle(color: Colors.black54, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _PrivacySection extends StatelessWidget {
  const _PrivacySection({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(body, style: const TextStyle(height: 1.5)),
          ],
        ),
      ),
    );
  }
}
