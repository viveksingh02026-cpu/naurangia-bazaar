import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/features/seller/seller_providers.dart';

class SellerHistoryTab extends ConsumerWidget {
  const SellerHistoryTab({
    super.key,
    required this.shopId,
  });

  final String shopId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logsAsync = ref.watch(sellerAuditLogsProvider(shopId));
    final strings = ref.watch(appStringsProvider);

    return logsAsync.when(
      loading: () => AppLoadingState(message: strings.loading),
      error: (e, _) => AppErrorState(
        message: '${strings.errorGeneric}\n$e',
        retryLabel: strings.retry,
        onRetry: () => ref.invalidate(sellerAuditLogsProvider(shopId)),
      ),
      data: (logs) {
        if (logs.isEmpty) {
          return AppEmptyState(
            icon: Icons.history_rounded,
            title: strings.isHindi
                ? 'अभी कोई अपडेट इतिहास नहीं है'
                : 'No update history yet',
            subtitle: strings.isHindi
                ? 'आपके उत्पादों और दामों के हर बदलाव का रिकॉर्ड यहाँ दिखेगा।'
                : 'Every price and stock update you make will appear here.',
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: logs.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final log = logs[index];
            return Card(
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppColors.primarySoft,
                  child: Icon(
                    Icons.history_rounded,
                    color: AppColors.primary,
                  ),
                ),
                title: Text(
                  log.summary,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  [
                    log.action,
                    if (log.previousValue != null) 'From ${log.previousValue}',
                    if (log.newValue != null) 'To ${log.newValue}',
                    AppFormatters.formatRelativeTime(
                      log.timestamp,
                      languageCode: strings.languageCode,
                    ),
                  ].join(' • '),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
