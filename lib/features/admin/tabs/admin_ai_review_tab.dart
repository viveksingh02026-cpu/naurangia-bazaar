import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image.dart';
import 'package:naurangia_bazaar/features/admin/admin_providers.dart';

class AdminAiReviewTab extends ConsumerStatefulWidget {
  const AdminAiReviewTab({super.key});

  @override
  ConsumerState<AdminAiReviewTab> createState() => _AdminAiReviewTabState();
}

class _AdminAiReviewTabState extends ConsumerState<AdminAiReviewTab>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final Set<String> _selectedItemKeys = <String>{};
  bool _busy = false;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _openAiBudgetSettings(AiRuntimeConfigModel current) async {
    final budgetCtrl =
        TextEditingController(text: current.monthlyBudgetUsd.toStringAsFixed(2));
    final dailyJobsCtrl =
        TextEditingController(text: current.maxSellerDailyJobs.toString());
    final dailyItemsCtrl =
        TextEditingController(text: current.maxSellerDailyAiItems.toString());
    final dailyEnhCtrl = TextEditingController(
      text: current.maxSellerDailyEnhancements.toString(),
    );
    var enabled = current.enabled;
    var enableNano = current.enableNanoBananaEnhance;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('AI Quota & Budget Controls'),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SwitchListTile(
                    value: enabled,
                    onChanged: (v) => setLocal(() => enabled = v),
                    title: const Text('Enable Seller AI Assistant'),
                  ),
                  SwitchListTile(
                    value: enableNano,
                    onChanged: (v) => setLocal(() => enableNano = v),
                    title: const Text('Allow Nano Banana BG Removal'),
                  ),
                  TextField(
                    controller: budgetCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Monthly AI Spend Cap (USD)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: dailyJobsCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Max Daily Upload Jobs per Shop',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: dailyItemsCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Max Daily Extracted Items per Shop',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: dailyEnhCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Max Daily Image Enhancements per Shop',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final cfg = AiRuntimeConfigModel(
                  enabled: enabled,
                  monthlyBudgetUsd:
                      double.tryParse(budgetCtrl.text.trim()) ??
                          current.monthlyBudgetUsd,
                  maxSellerDailyJobs:
                      int.tryParse(dailyJobsCtrl.text.trim()) ??
                          current.maxSellerDailyJobs,
                  maxSellerDailyAiItems:
                      int.tryParse(dailyItemsCtrl.text.trim()) ??
                          current.maxSellerDailyAiItems,
                  maxSellerDailyEnhancements:
                      int.tryParse(dailyEnhCtrl.text.trim()) ??
                          current.maxSellerDailyEnhancements,
                  enableNanoBananaEnhance: enableNano,
                  textModel: current.textModel,
                  imageModel: current.imageModel,
                );
                await ref.read(aiListingRepositoryProvider).saveAiConfig(cfg);
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Save Quotas'),
            ),
          ],
        ),
      ),
    );
    budgetCtrl.dispose();
    dailyJobsCtrl.dispose();
    dailyItemsCtrl.dispose();
    dailyEnhCtrl.dispose();
  }

  Future<void> _moderateItems({
    required List<ProductImportItem> items,
    required String action,
    bool promptNote = false,
  }) async {
    String note = '';
    if (promptNote) {
      final ctrl = TextEditingController();
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(
            action == 'reject'
                ? 'Reject Selected Item(s)'
                : 'Request Seller Corrections',
          ),
          content: TextField(
            controller: ctrl,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Reason / instructions for seller *',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Confirm'),
            ),
          ],
        ),
      );
      note = ctrl.text.trim();
      ctrl.dispose();
      if (confirmed != true) return;
    }

    setState(() => _busy = true);
    try {
      // Group items by jobId for clean atomic calls
      final byJob = <String, List<String>>{};
      for (final it in items) {
        byJob.putIfAbsent(it.jobId, () => <String>[]).add(it.itemId);
      }
      int totalProcessed = 0;
      for (final entry in byJob.entries) {
        final res =
            await ref.read(aiListingRepositoryProvider).adminReviewItems(
                  jobId: entry.key,
                  action: action,
                  itemIds: entry.value,
                  note: note,
                );
        totalProcessed += res.processedCount;
      }
      _selectedItemKeys.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Processed $totalProcessed item(s) ($action).'),
            backgroundColor: AppColors.secondaryDark,
          ),
        );
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Action failed: $err'),
            backgroundColor: AppColors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final queueAsync = ref.watch(adminAiReviewQueueProvider);
    final jobsAsync = ref.watch(adminAllImportJobsProvider);
    final logsAsync = ref.watch(adminProductAuditLogsProvider);
    final shops = ref.watch(adminShopsProvider).value ?? const <Shop>[];
    final config = ref.watch(adminAiConfigProvider).value ??
        const AiRuntimeConfigModel();
    final usageList = ref.watch(adminAiMonthlyUsageProvider).value ??
        const <AiMonthlyUsageModel>[];
    final currentMonthSpend =
        usageList.isNotEmpty ? usageList.first.totalCostUsd : 0.0;
    final shopsById = {for (final s in shops) s.shopId: s};

    final queueCount = queueAsync.value?.length ?? 0;
    final jobsList = jobsAsync.value ?? const <ProductImportJob>[];
    final totalPublishedViaAi =
        jobsList.fold<int>(0, (sum, j) => sum + j.publishedCount);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
          child: Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'AI Product Assistant Control Center',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  Text(
                    'Queue: $queueCount pending • Total Jobs: ${jobsList.length} • Published: $totalPublishedViaAi • Month Spend: \$${currentMonthSpend.toStringAsFixed(3)} / \$${config.monthlyBudgetUsd.toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                children: [
                  SizedBox(
                    width: 220,
                    child: TextField(
                      decoration: const InputDecoration(
                        isDense: true,
                        hintText: 'Search shop, product, job...',
                        prefixIcon: Icon(Icons.search_rounded, size: 18),
                      ),
                      onChanged: (v) =>
                          setState(() => _search = v.trim().toLowerCase()),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _openAiBudgetSettings(config),
                    icon: const Icon(Icons.tune_rounded, size: 18),
                    label: const Text('Quotas & Budget'),
                  ),
                ],
              ),
            ],
          ),
        ),
        Material(
          color: AppColors.surface,
          child: TabBar(
            controller: _tabController,
            isScrollable: true,
            labelColor: AppColors.primary,
            unselectedLabelColor: AppColors.textSecondary,
            indicatorColor: AppColors.primary,
            tabs: [
              Tab(text: 'Review Queue ($queueCount)'),
              Tab(text: 'All Upload Jobs (${jobsList.length})'),
              const Tab(text: 'Seller AI Stats'),
              const Tab(text: 'AI Processing Logs'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              // Tab 1: Product Review Queue + Bulk Moderation
              queueAsync.when(
                loading: () => const AppLoadingState(),
                error: (e, _) => AppErrorState(
                  message: 'Failed to load AI review queue: $e',
                  retryLabel: 'Retry',
                  onRetry: () => ref.invalidate(adminAiReviewQueueProvider),
                ),
                data: (items) {
                  final filtered = items.where((it) {
                    if (_search.isEmpty) return true;
                    final shopName = shopsById[it.shopId]?.name ?? it.shopId;
                    return '${it.name} ${it.brand} $shopName ${it.jobId}'
                        .toLowerCase()
                        .contains(_search);
                  }).toList();

                  if (filtered.isEmpty) {
                    return const AppEmptyState(
                      icon: Icons.verified_outlined,
                      title: 'AI Review Queue is Clear',
                      subtitle:
                          'Seller-confirmed items awaiting Admin approval appear here.',
                    );
                  }

                  final selectedItems = filtered
                      .where(
                        (it) => _selectedItemKeys
                            .contains('${it.jobId}::${it.itemId}'),
                      )
                      .toList();

                  return Column(
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 8,
                        ),
                        color: AppColors.primarySoft,
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            TextButton.icon(
                              onPressed: () {
                                setState(() {
                                  if (selectedItems.length == filtered.length) {
                                    _selectedItemKeys.clear();
                                  } else {
                                    _selectedItemKeys.addAll(
                                      filtered.map(
                                        (e) => '${e.jobId}::${e.itemId}',
                                      ),
                                    );
                                  }
                                });
                              },
                              icon: const Icon(Icons.select_all_rounded, size: 18),
                              label: Text(
                                selectedItems.length == filtered.length
                                    ? 'Deselect All'
                                    : 'Select All (${filtered.length})',
                              ),
                            ),
                            if (selectedItems.isNotEmpty) ...[
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.secondaryDark,
                                ),
                                onPressed: _busy
                                    ? null
                                    : () => _moderateItems(
                                          items: selectedItems,
                                          action: 'approve_and_publish',
                                        ),
                                icon: const Icon(Icons.publish_rounded, size: 16),
                                label: Text(
                                  'Bulk Approve & Publish (${selectedItems.length})',
                                ),
                              ),
                              OutlinedButton(
                                onPressed: _busy
                                    ? null
                                    : () => _moderateItems(
                                          items: selectedItems,
                                          action: 'request_corrections',
                                          promptNote: true,
                                        ),
                                child: const Text('Bulk Request Corrections'),
                              ),
                              OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.red,
                                ),
                                onPressed: _busy
                                    ? null
                                    : () => _moderateItems(
                                          items: selectedItems,
                                          action: 'reject',
                                          promptNote: true,
                                        ),
                                child: const Text('Bulk Reject'),
                              ),
                            ],
                          ],
                        ),
                      ),
                      Expanded(
                        child: ListView.separated(
                          padding: const EdgeInsets.all(20),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 10),
                          itemBuilder: (context, idx) {
                            final item = filtered[idx];
                            final key = '${item.jobId}::${item.itemId}';
                            final isChecked = _selectedItemKeys.contains(key);
                            final shopName =
                                shopsById[item.shopId]?.name ?? item.shopId;

                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Checkbox(
                                          value: isChecked,
                                          onChanged: (v) => setState(() {
                                            if (v == true) {
                                              _selectedItemKeys.add(key);
                                            } else {
                                              _selectedItemKeys.remove(key);
                                            }
                                          }),
                                        ),
                                        BazaarImage(
                                          imageUrl: item.displayImageUrl,
                                          width: 64,
                                          height: 64,
                                          borderRadius: 12,
                                          fallbackIcon:
                                              Icons.inventory_2_outlined,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                '${item.brand} ${item.name} (${item.quantity} ${item.unit})',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 15,
                                                ),
                                              ),
                                              Text(
                                                '$shopName • ${AppFormatters.formatPrice(item.price)} • ${item.suggestedCategoryName}',
                                                style: const TextStyle(
                                                  color:
                                                      AppColors.textSecondary,
                                                  fontSize: 13,
                                                ),
                                              ),
                                              if (item.description.isNotEmpty)
                                                Text(
                                                  item.description,
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (item.missingFields.isNotEmpty ||
                                        item.duplicateCandidates.isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 6,
                                        children: [
                                          for (final mf in item.missingFields)
                                            Chip(
                                              backgroundColor:
                                                  AppColors.orangeSoft,
                                              label: Text(
                                                'Missing Info: $mf',
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  color: AppColors.orangeDark,
                                                ),
                                              ),
                                            ),
                                          for (final dup
                                              in item.duplicateCandidates)
                                            Chip(
                                              backgroundColor:
                                                  AppColors.redSoft,
                                              label: Text(
                                                'Duplicate Alert: ${dup.brand} ${dup.shopProductName} (${(dup.similarityScore * 100).round()}%)',
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  color: AppColors.redDark,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                    const SizedBox(height: 10),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        FilledButton.icon(
                                          style: FilledButton.styleFrom(
                                            backgroundColor:
                                                AppColors.secondaryDark,
                                          ),
                                          onPressed: _busy
                                              ? null
                                              : () => _moderateItems(
                                                    items: [item],
                                                    action:
                                                        'approve_and_publish',
                                                  ),
                                          icon: const Icon(
                                            Icons.check_circle_outline,
                                            size: 16,
                                          ),
                                          label:
                                              const Text('Approve & Publish'),
                                        ),
                                        OutlinedButton(
                                          onPressed: _busy
                                              ? null
                                              : () => _moderateItems(
                                                    items: [item],
                                                    action:
                                                        'request_corrections',
                                                    promptNote: true,
                                                  ),
                                          child:
                                              const Text('Request Corrections'),
                                        ),
                                        OutlinedButton(
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: AppColors.red,
                                          ),
                                          onPressed: _busy
                                              ? null
                                              : () => _moderateItems(
                                                    items: [item],
                                                    action: 'reject',
                                                    promptNote: true,
                                                  ),
                                          child: const Text('Reject'),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  );
                },
              ),

              // Tab 2: All Seller Upload Jobs
              jobsAsync.when(
                loading: () => const AppLoadingState(),
                error: (e, _) => AppErrorState(
                  message: 'Failed loading jobs: $e',
                  retryLabel: 'Retry',
                  onRetry: () => ref.invalidate(adminAllImportJobsProvider),
                ),
                data: (jobs) {
                  if (jobs.isEmpty) {
                    return const AppEmptyState(
                      icon: Icons.upload_file_outlined,
                      title: 'No Seller Upload Jobs',
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.all(20),
                    itemCount: jobs.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, idx) {
                      final j = jobs[idx];
                      final shopName = shopsById[j.shopId]?.name ?? j.shopId;
                      return Card(
                        child: ListTile(
                          leading: const Icon(
                            Icons.auto_awesome_motion_rounded,
                            color: AppColors.primary,
                          ),
                          title: Text(
                            '$shopName • ${j.sourceType.toUpperCase()} (${j.totalItems} items)',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            'Status: ${j.status.value} • Draft: ${j.draftCount} • Published: ${j.publishedCount} • Missing: ${j.missingInfoCount} • Dups: ${j.duplicateAlertCount} • Cost: \$${j.estimatedCostUsd.toStringAsFixed(4)}${j.errorMessage.isNotEmpty ? "\nError: ${j.errorMessage}" : ""}',
                          ),
                        ),
                      );
                    },
                  );
                },
              ),

              // Tab 3: Seller-wise Listing Statistics
              _SellerStatsTab(jobs: jobsList, shopsById: shopsById),

              // Tab 4: AI Processing Logs
              logsAsync.when(
                loading: () => const AppLoadingState(),
                error: (e, _) => AppErrorState(
                  message: 'Failed loading AI logs: $e',
                  retryLabel: 'Retry',
                  onRetry: () => ref.invalidate(adminProductAuditLogsProvider),
                ),
                data: (logs) {
                  if (logs.isEmpty) {
                    return const AppEmptyState(
                      icon: Icons.history_rounded,
                      title: 'No AI Processing Logs Yet',
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.all(20),
                    itemCount: logs.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, idx) {
                      final log = logs[idx];
                      final shopName = shopsById[log.shopId]?.name ?? log.shopId;
                      return Card(
                        child: ListTile(
                          leading: const Icon(
                            Icons.terminal_rounded,
                            color: AppColors.primary,
                          ),
                          title: Text(
                            '${log.action} (${log.actorRole}) • $shopName',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${log.fromStatus} -> ${log.toStatus}\n${log.details}${log.model != null ? "\nModel: ${log.model} | Tokens: ${log.tokensUsed ?? 0} | \$${(log.estimatedCostUsd ?? 0).toStringAsFixed(4)}" : ""}',
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SellerStatsTab extends StatelessWidget {
  const _SellerStatsTab({
    required this.jobs,
    required this.shopsById,
  });

  final List<ProductImportJob> jobs;
  final Map<String, Shop> shopsById;

  @override
  Widget build(BuildContext context) {
    if (jobs.isEmpty) {
      return const AppEmptyState(
        icon: Icons.bar_chart_rounded,
        title: 'No Seller AI Statistics Yet',
      );
    }

    final statsByShop = <String, ({
      int jobs,
      int items,
      int published,
      int rejected,
      int tokens,
      double cost,
    })>{};

    for (final j in jobs) {
      final prev = statsByShop[j.shopId] ??
          (jobs: 0, items: 0, published: 0, rejected: 0, tokens: 0, cost: 0.0);
      statsByShop[j.shopId] = (
        jobs: prev.jobs + 1,
        items: prev.items + j.totalItems,
        published: prev.published + j.publishedCount,
        rejected: prev.rejected + j.rejectedCount,
        tokens: prev.tokens + j.estimatedTokens,
        cost: prev.cost + j.estimatedCostUsd,
      );
    }

    final entries = statsByShop.entries.toList()
      ..sort((a, b) => b.value.items.compareTo(a.value.items));

    return ListView.separated(
      padding: const EdgeInsets.all(20),
      itemCount: entries.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, idx) {
        final e = entries[idx];
        final shopName = shopsById[e.key]?.name ?? e.key;
        final s = e.value;
        return Card(
          child: ListTile(
            leading: const CircleAvatar(
              backgroundColor: AppColors.primarySoft,
              child: Icon(Icons.store_rounded, color: AppColors.primary),
            ),
            title: Text(
              shopName,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: Text(
              'Jobs: ${s.jobs} • Extracted: ${s.items} • Published: ${s.published} • Rejected: ${s.rejected}\nTokens: ${s.tokens} • Est. AI Cost: \$${s.cost.toStringAsFixed(4)}',
            ),
          ),
        );
      },
    );
  }
}
