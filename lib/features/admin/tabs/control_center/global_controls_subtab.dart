import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';

class GlobalControlsSubtab extends StatelessWidget {
  const GlobalControlsSubtab({
    super.key,
    required this.controls,
    required this.onChanged,
  });

  final GlobalSystemControls controls;
  final ValueChanged<GlobalSystemControls> onChanged;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Maintenance Mode',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  'Temporarily block app access while keeping Admin login active so you can lift maintenance anytime.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: controls.maintenanceModeTarget,
                  decoration: const InputDecoration(
                    labelText: 'Maintenance Scope',
                  ),
                  items: const [
                    DropdownMenuItem(value: 'none', child: Text('Off (Normal Operation)')),
                    DropdownMenuItem(value: 'customers', child: Text('Customers Only')),
                    DropdownMenuItem(value: 'sellers', child: Text('Sellers Only')),
                    DropdownMenuItem(value: 'all', child: Text('All (Customers & Sellers)')),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      onChanged(controls.copyWith(maintenanceModeTarget: value));
                    }
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: ValueKey('maint_msg_${controls.maintenanceMessage}'),
                  initialValue: controls.maintenanceMessage,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Maintenance Notice Message',
                  ),
                  onChanged: (v) =>
                      onChanged(controls.copyWith(maintenanceMessage: v)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Force App Update',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    'Require versions below minimum version to update before browsing.',
                  ),
                  value: controls.forceUpdateEnabled,
                  onChanged: (v) =>
                      onChanged(controls.copyWith(forceUpdateEnabled: v)),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  key: ValueKey('min_ver_${controls.minAppVersion}'),
                  initialValue: controls.minAppVersion,
                  decoration: const InputDecoration(
                    labelText: 'Minimum Required App Version (e.g. 2.0.0)',
                  ),
                  onChanged: (v) => onChanged(controls.copyWith(minAppVersion: v)),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  key: ValueKey('upd_msg_${controls.forceUpdateMessage}'),
                  initialValue: controls.forceUpdateMessage,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Force Update Message',
                  ),
                  onChanged: (v) =>
                      onChanged(controls.copyWith(forceUpdateMessage: v)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Global Announcement Banner',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    'Show a pinned notice bar across Customer and Seller shells.',
                  ),
                  value: controls.announcementEnabled,
                  onChanged: (v) =>
                      onChanged(controls.copyWith(announcementEnabled: v)),
                ),
                TextFormField(
                  key: ValueKey('ann_text_${controls.announcementText}'),
                  initialValue: controls.announcementText,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Announcement Text',
                    hintText: 'e.g. Same-day evening delivery slots open until 7 PM!',
                  ),
                  onChanged: (v) =>
                      onChanged(controls.copyWith(announcementText: v)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Authentication Method Toggles',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  'Hide or show login providers dynamically without deleting auth code. Password sign-in stays enabled.',
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: AppColors.textSecondary),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Google Sign-In Button'),
                  value: controls.googleSignInEnabled,
                  onChanged: (v) =>
                      onChanged(controls.copyWith(googleSignInEnabled: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Phone / SMS OTP Sign-In'),
                  subtitle: const Text('Note: Firebase Phone OTP requires Blaze billing.'),
                  value: controls.phoneOtpEnabled,
                  onChanged: (v) =>
                      onChanged(controls.copyWith(phoneOtpEnabled: v)),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
