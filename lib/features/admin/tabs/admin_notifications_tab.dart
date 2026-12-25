import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/features/admin/admin_providers.dart';

class AdminNotificationsTab extends ConsumerStatefulWidget {
  const AdminNotificationsTab({super.key});

  @override
  ConsumerState<AdminNotificationsTab> createState() =>
      _AdminNotificationsTabState();
}

class _AdminNotificationsTabState extends ConsumerState<AdminNotificationsTab> {
  final _titleCtrl = TextEditingController();
  final _bodyCtrl = TextEditingController();
  String _targetRole = 'all';
  bool _sending = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  Future<void> _send(String adminUid) async {
    if (_titleCtrl.text.trim().isEmpty || _bodyCtrl.text.trim().isEmpty) {
      return;
    }
    setState(() => _sending = true);
    try {
      await ref.read(notificationRepositoryProvider).sendNotification(
            senderAdminUid: adminUid,
            recipientRole: _targetRole,
            title: _titleCtrl.text.trim(),
            body: _bodyCtrl.text.trim(),
            type: 'promo',
          );
      _titleCtrl.clear();
      _bodyCtrl.clear();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Notification sent successfully!')),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final adminUid = ref.watch(currentUserProfileProvider).value?.uid ?? '';
    final listAsync = ref.watch(adminNotificationsProvider);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Send Marketplace Notification',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _targetRole,
                  decoration: const InputDecoration(labelText: 'Audience'),
                  items: const [
                    DropdownMenuItem(value: 'all', child: Text('All Users')),
                    DropdownMenuItem(value: 'customer', child: Text('Customers Only')),
                    DropdownMenuItem(value: 'seller', child: Text('Sellers Only')),
                    DropdownMenuItem(value: 'admin', child: Text('Admins Only')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _targetRole = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _titleCtrl,
                  decoration: const InputDecoration(labelText: 'Notification Title *'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _bodyCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Message *'),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _sending ? null : () => _send(adminUid),
                  icon: const Icon(Icons.send_rounded),
                  label: Text(_sending ? 'Sending...' : 'Broadcast Notification'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        const Text(
          'Notification History & System Alerts',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        listAsync.when(
          loading: () => const AppLoadingState(),
          error: (e, _) => AppErrorState(message: '$e'),
          data: (items) {
            if (items.isEmpty) {
              return const AppEmptyState(
                icon: Icons.notifications_none_rounded,
                title: 'No notifications yet',
              );
            }
            return Column(
              children: [
                for (final n in items)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: AppColors.primarySoft,
                        child: const Icon(
                          Icons.notifications_active_outlined,
                          color: AppColors.primary,
                        ),
                      ),
                      title: Text(
                        n.title,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${n.body}\nTo: ${n.recipientRole} • ${AppFormatters.formatRelativeTime(n.createdAt)}',
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
