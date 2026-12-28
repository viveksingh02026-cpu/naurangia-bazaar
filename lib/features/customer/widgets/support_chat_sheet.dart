import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/contact_launcher.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/core/widgets/access_gates.dart';

class SupportChatFab extends ConsumerWidget {
  const SupportChatFab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    return FeatureGate(
      featureKey: 'customer.help_fab',
      child: FloatingActionButton.extended(
        heroTag: 'naurangia_support_chat_fab',
        onPressed: () => showSupportChatSheet(context),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.support_agent_rounded),
        label: Text(
          strings.isHindi ? 'मदद' : 'Help Chat',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

Future<void> showSupportChatSheet(
  BuildContext context, {
  String initialCategory = 'general',
}) async {
  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: _SupportChatSheetBody(initialCategory: initialCategory),
    ),
  );
}

class _SupportChatSheetBody extends ConsumerStatefulWidget {
  const _SupportChatSheetBody({required this.initialCategory});

  final String initialCategory;

  @override
  ConsumerState<_SupportChatSheetBody> createState() =>
      _SupportChatSheetBodyState();
}

class _SupportChatSheetBodyState extends ConsumerState<_SupportChatSheetBody> {
  final _subjectCtrl = TextEditingController();
  final _messageCtrl = TextEditingController();
  final _replyCtrl = TextEditingController();
  late String _category;
  String? _activeTicketId;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _category = widget.initialCategory;
  }

  @override
  void dispose() {
    _subjectCtrl.dispose();
    _messageCtrl.dispose();
    _replyCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitNewTicket(AppUser user) async {
    final subject = _subjectCtrl.text.trim();
    final msg = _messageCtrl.text.trim();
    if (subject.isEmpty || msg.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter subject and message.')),
      );
      return;
    }
    setState(() => _submitting = true);
    try {
      final id = await ref.read(supportTicketRepositoryProvider).createTicket(
            user: user,
            subject: subject,
            message: msg,
            category: _category,
          );
      if (!mounted) return;
      _subjectCtrl.clear();
      _messageCtrl.clear();
      setState(() => _activeTicketId = id);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not send message: $e')),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _sendReply(SupportTicket ticket, AppUser user) async {
    final text = _replyCtrl.text.trim();
    if (text.isEmpty) return;
    setState(() => _submitting = true);
    try {
      await ref.read(supportTicketRepositoryProvider).addReply(
            ticket: ticket,
            sender: user,
            text: text,
          );
      _replyCtrl.clear();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to reply: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final profile = ref.watch(currentUserProfileProvider).value;
    final settings = ref.watch(publicSettingsProvider).value;
    final tickets =
        ref.watch(userTicketsProvider).value ?? const <SupportTicket>[];

    final activeTicket = _activeTicketId == null
        ? null
        : tickets.where((t) => t.ticketId == _activeTicketId).firstOrNull;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      maxChildSize: 0.92,
      minChildSize: 0.45,
      builder: (context, scrollCtrl) {
        return ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    gradient: AppColors.purpleGradient,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.support_agent_rounded,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings.helpSupport,
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        strings.isHindi
                            ? 'नौरंगिया बाज़ार सहायता टीम'
                            : 'Naurangia Bazaar Support Desk',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                if (activeTicket != null)
                  TextButton.icon(
                    onPressed: () => setState(() => _activeTicketId = null),
                    icon: const Icon(Icons.arrow_back_rounded, size: 16),
                    label: Text(strings.isHindi ? 'सभी टिकट' : 'All Tickets'),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (settings != null &&
                (settings.supportPhone.trim().isNotEmpty ||
                    settings.supportWhatsapp.trim().isNotEmpty))
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (settings.supportPhone.trim().isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: () =>
                          ContactLauncher.callPhone(settings.supportPhone),
                      icon: const Icon(Icons.call_rounded, size: 17),
                      label: Text('${strings.callShop} Support'),
                    ),
                  if (settings.supportWhatsapp.trim().isNotEmpty)
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.whatsapp,
                      ),
                      onPressed: () => ContactLauncher.openWhatsApp(
                        settings.supportWhatsapp,
                        message: 'Namaste Naurangia Bazaar Support, I need help.',
                      ),
                      icon: const Icon(Icons.chat_rounded, size: 17),
                      label: const Text('WhatsApp Support'),
                    ),
                ],
              ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  final router = GoRouter.of(context);
                  Navigator.of(context).pop();
                  router.push('/how-to-use');
                },
                icon: const Icon(Icons.ondemand_video_rounded, size: 18),
                label: Text('${strings.howToUseApp} • ${strings.watchVideo}'),
              ),
            ),
            const SizedBox(height: 14),
            if (profile == null) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.isHindi
                          ? 'लाइव सहायता टिकट बनाने के लिए साइन इन करें'
                          : 'Sign in to start a tracked support chat',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryDark,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      strings.isHindi
                          ? 'आप बिना लॉगिन के ऊपर दिए गए कॉल या व्हाट्सऐप बटन से भी संपर्क कर सकते हैं।'
                          : 'You can also use the Call or WhatsApp support buttons above directly without signing in.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () {
                        Navigator.of(context).pop();
                        context.go('/login');
                      },
                      icon: const Icon(Icons.login_rounded, size: 18),
                      label: Text(strings.loginOrRegister),
                    ),
                  ],
                ),
              ),
            ] else if (activeTicket != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.canvas,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            activeTicket.subject,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        Chip(
                          label: Text(
                            activeTicket.status.value.toUpperCase(),
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    for (final m in activeTicket.messages) ...[
                      Align(
                        alignment: m.senderUid == profile.uid
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: m.senderUid == profile.uid
                                ? AppColors.primarySoft
                                : Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${m.senderName} (${m.senderRole})',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                              const SizedBox(height: 2),
                              Text(m.text),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (activeTicket.status == TicketStatus.resolved ||
                  activeTicket.status == TicketStatus.closed)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.canvas,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Text(
                    strings.isHindi
                        ? 'यह सहायता टिकट बंद/समाधान हो चुका है।'
                        : 'This ticket is ${activeTicket.status.value}.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.textMuted,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _replyCtrl,
                        decoration: InputDecoration(
                          hintText: strings.isHindi
                              ? 'संदेश लिखें...'
                              : 'Type your reply...',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _submitting
                          ? null
                          : () => _sendReply(activeTicket, profile),
                      child: const Icon(Icons.send_rounded, size: 18),
                    ),
                  ],
                ),
            ] else ...[
              Text(
                strings.isHindi
                    ? 'नया सहायता टिकट / शिकायत दर्ज करें'
                    : 'Start a New Support Request',
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: InputDecoration(
                  labelText: strings.isHindi ? 'विषय श्रेणी' : 'Issue Type',
                ),
                items: const [
                  DropdownMenuItem(value: 'general', child: Text('General Help')),
                  DropdownMenuItem(value: 'order', child: Text('Order & Delivery')),
                  DropdownMenuItem(value: 'shop', child: Text('Shop / Price Issue')),
                  DropdownMenuItem(value: 'payment', child: Text('COD / UPI Payment')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _category = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _subjectCtrl,
                decoration: InputDecoration(
                  labelText: strings.isHindi ? 'संक्षिप्त विषय *' : 'Subject *',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _messageCtrl,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText:
                      strings.isHindi ? 'पूरी जानकारी लिखें *' : 'Message *',
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _submitting ? null : () => _submitNewTicket(profile),
                icon: const Icon(Icons.send_rounded, size: 18),
                label: Text(
                  _submitting
                      ? strings.loading
                      : (strings.isHindi ? 'मदद अनुरोध भेजें' : 'Submit Ticket'),
                ),
              ),
              if (tickets.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text(
                  strings.isHindi
                      ? 'आपके पिछले सहायता टिकट (${tickets.length})'
                      : 'Your Support Tickets (${tickets.length})',
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                for (final t in tickets)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      onTap: () => setState(() => _activeTicketId = t.ticketId),
                      title: Text(
                        t.subject,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${t.status.value.toUpperCase()} • ${AppFormatters.formatRelativeTime(t.updatedAt, languageCode: strings.languageCode)}',
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                    ),
                  ),
              ],
            ],
          ],
        );
      },
    );
  }
}
