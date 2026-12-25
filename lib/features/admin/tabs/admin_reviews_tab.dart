import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/features/admin/admin_providers.dart';

class AdminReviewsTab extends ConsumerWidget {
  const AdminReviewsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final adminUid = ref.watch(currentUserProfileProvider).value?.uid ?? '';
    final reviewsAsync = ref.watch(adminReviewsProvider);

    return Column(
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Reviews & Ratings Moderation',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: reviewsAsync.when(
            loading: () => const AppLoadingState(),
            error: (e, _) => AppErrorState(message: '$e'),
            data: (reviews) {
              if (reviews.isEmpty) {
                return const AppEmptyState(
                  icon: Icons.star_outline_rounded,
                  title: 'No customer reviews yet',
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.all(20),
                itemCount: reviews.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, idx) {
                  final r = reviews[idx];
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${r.customerName} → ${r.shopName}',
                                  style: const TextStyle(fontWeight: FontWeight.w800),
                                ),
                              ),
                              Row(
                                children: List.generate(
                                  5,
                                  (i) => Icon(
                                    i < r.rating
                                        ? Icons.star_rounded
                                        : Icons.star_border_rounded,
                                    size: 16,
                                    color: AppColors.orange,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          if (r.comment.isNotEmpty) Text(r.comment),
                          if (r.sellerReply.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              'Seller reply: ${r.sellerReply}',
                              style: const TextStyle(
                                color: AppColors.primary,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Text(
                                AppFormatters.formatRelativeTime(r.createdAt),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const Spacer(),
                              Switch(
                                value: r.isVisible,
                                activeThumbColor: AppColors.secondary,
                                onChanged: (v) => ref
                                    .read(reviewRepositoryProvider)
                                    .moderateReview(
                                      adminUid: adminUid,
                                      review: r,
                                      isVisible: v,
                                    ),
                              ),
                              IconButton(
                                onPressed: () => ref
                                    .read(reviewRepositoryProvider)
                                    .deleteReview(
                                      adminUid: adminUid,
                                      review: r,
                                    ),
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  color: AppColors.red,
                                ),
                              ),
                            ],
                          ),
                        ],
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
