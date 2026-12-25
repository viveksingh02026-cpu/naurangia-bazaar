import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/features/admin/admin_providers.dart';

class AdminSupportTicketsTab extends ConsumerStatefulWidget {
  const AdminSupportTicketsTab({super.key});

  @override
  ConsumerState<AdminSupportTicketsTab> createState() =>
      _AdminSupportTicketsTabState();
}

class _AdminSupportTicketsTabState
    extends ConsumerState<AdminSupportTicketsTab> {
  String _roleFilter = 'all'; // 'all', 'customer', 'seller'
  TicketStatus? _statusFilter;

  Future<void> _openTicketThreadDialog(
    BuildContext context,
    SupportTicket ticket,
    AppUser adminUser,
  ) async {
    final replyCtrl = TextEditingController();
    var selectedStatus = ticket.status;
    var sending = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('${ticket.subject} (${ticket.requesterName})'),
          content: SizedBox(
            width: 500,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Role: ${ticket.requesterRole.value.toUpperCase()} • Phone: ${ticket.requesterPhone}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (final m in ticket.messages)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: m.senderUid == adminUser.uid
                            ? AppColors.primarySoft
                            : AppColors.canvas,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${m.senderName} (${m.senderRole})',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(m.text),
                        ],
                      ),
                    ),
                  const Divider(height: 20),
                  DropdownButtonFormField<TicketStatus>(
                    initialValue: selectedStatus,
                    decoration: const InputDecoration(labelText: 'Ticket Status'),
                    items: TicketStatus.values
                        .map(
                          (s) => DropdownMenuItem(
                            value: s,
                            child: Text(s.value.replaceAll('_', ' ').toUpperCase()),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDialogState(() => selectedStatus = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: replyCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Admin Reply Message',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: sending ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Close'),
            ),
            FilledButton(
              onPressed: sending
                  ? null
                  : () async {
                      setDialogState(() => sending = true);
                      try {
                        if (replyCtrl.text.trim().isNotEmpty) {
                          await ref.read(supportTicketRepositoryProvider).addReply(
                                ticket: ticket,
                                sender: adminUser,
                                text: replyCtrl.text.trim(),
                                nextStatus: selectedStatus,
                              );
                        } else if (selectedStatus != ticket.status) {
                          await ref
                              .read(supportTicketRepositoryProvider)
                              .updateStatus(
                                adminUid: adminUser.uid,
                                ticket: ticket,
                                status: selectedStatus,
                              );
                        }
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      } finally {
                        if (ctx.mounted) setDialogState(() => sending = false);
                      }
                    },
              child: Text(sending ? 'Sending...' : 'Save / Send Reply'),
            ),
          ],
        ),
      ),
    );
    replyCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final adminUser = ref.watch(currentUserProfileProvider).value;
    final ticketsAsync = ref.watch(adminTicketsProvider);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Support Tickets & Complaints',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('All'),
                    selected: _roleFilter == 'all',
                    onSelected: (_) => setState(() => _roleFilter = 'all'),
                  ),
                  ChoiceChip(
                    label: const Text('Customer Complaints'),
                    selected: _roleFilter == 'customer',
                    onSelected: (_) => setState(() => _roleFilter = 'customer'),
                  ),
                  ChoiceChip(
                    label: const Text('Seller Complaints'),
                    selected: _roleFilter == 'seller',
                    onSelected: (_) => setState(() => _roleFilter = 'seller'),
                  ),
                  for (final s in TicketStatus.values)
                    FilterChip(
                      label: Text(s.value.replaceAll('_', ' ').toUpperCase()),
                      selected: _statusFilter == s,
                      onSelected: (sel) =>
                          setState(() => _statusFilter = sel ? s : null),
                    ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: ticketsAsync.when(
            loading: () => const AppLoadingState(),
            error: (e, _) => AppErrorState(message: '$e'),
            data: (tickets) {
              final filtered = tickets.where((t) {
                if (_roleFilter == 'customer' &&
                    t.requesterRole != UserRole.customer) {
                  return false;
                }
                if (_roleFilter == 'seller' &&
                    t.requesterRole != UserRole.seller) {
                  return false;
                }
                if (_statusFilter != null && t.status != _statusFilter) {
                  return false;
                }
                return true;
              }).toList();

              if (filtered.isEmpty) {
                return const AppEmptyState(
                  icon: Icons.support_agent_outlined,
                  title: 'No support tickets matching filter',
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.all(20),
                itemCount: filtered.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, idx) {
                  final t = filtered[idx];
                  return Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(14),
                      leading: CircleAvatar(
                        backgroundColor: t.status == TicketStatus.resolved ||
                                t.status == TicketStatus.closed
                            ? AppColors.secondarySoft
                            : AppColors.orangeSoft,
                        child: Icon(
                          Icons.chat_bubble_outline_rounded,
                          color: t.status == TicketStatus.resolved ||
                                  t.status == TicketStatus.closed
                              ? AppColors.inStock
                              : AppColors.orangeDark,
                        ),
                      ),
                      title: Text(
                        '${t.subject} • ${t.requesterName}',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text(
                        '${t.requesterRole.value.toUpperCase()} • ${t.status.value.toUpperCase()} • ${AppFormatters.formatRelativeTime(t.updatedAt)}\n${t.message}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: FilledButton(
                        onPressed: adminUser == null
                            ? null
                            : () => _openTicketThreadDialog(
                                  context,
                                  t,
                                  adminUser,
                                ),
                        child: const Text('Reply / Resolve'),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
