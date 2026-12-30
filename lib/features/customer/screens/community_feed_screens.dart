import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image.dart';
import 'package:naurangia_bazaar/features/customer/widgets/community_discovery_widgets.dart';

/// Full-screen Story Reader displaying a shopkeeper story and a "Visit Shop" CTA.
class CustomerStoryReaderScreen extends ConsumerWidget {
  const CustomerStoryReaderScreen({
    super.key,
    required this.feedId,
    this.initialStory,
  });

  final String feedId;
  final BazaarFeedItem? initialStory;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    final storiesAsync = ref.watch(sellerStoriesProvider);
    final stories = storiesAsync.value ?? const <BazaarFeedItem>[];
    final story = stories.where((s) => s.feedId == feedId).firstOrNull ??
        initialStory;

    if (storiesAsync.isLoading && story == null) {
      return Scaffold(body: AppLoadingState(message: strings.loading));
    }

    if (story == null) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.close_rounded),
            onPressed: () =>
                context.canPop() ? context.pop() : context.go('/'),
          ),
          title: Text(strings.sellerStories),
        ),
        body: AppEmptyState(
          icon: Icons.auto_stories_outlined,
          title: strings.isHindi
              ? 'यह कहानी उपलब्ध नहीं है।'
              : 'This seller story is no longer available.',
          action: FilledButton(
            onPressed: () => context.go('/'),
            child: Text(strings.home),
          ),
        ),
      );
    }

    final heroUrl = story.effectiveThumbnailUrl;
    final areaLabel = story.area.trim().isEmpty || story.area == 'all'
        ? (strings.isHindi ? 'नौरंगिया बाज़ार' : 'Naurangia Bazaar')
        : story.area;
    final bodyText =
        story.content.trim().isNotEmpty ? story.content.trim() : story.summary;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F5FA),
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => context.canPop() ? context.pop() : context.go('/'),
        ),
        title: Text(strings.sellerStories),
        actions: [
          IconButton(
            tooltip: 'EN / हिं',
            onPressed: () => ref.read(localeProvider.notifier).toggle(),
            icon: Text(
              strings.isHindi ? 'EN' : 'हि',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints:
              const BoxConstraints(maxWidth: AppBreakpoints.maxContentWidth),
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  children: [
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final bannerHeight =
                            (constraints.maxWidth / 2.4).clamp(145.0, 155.0);
                        if (heroUrl.isNotEmpty) {
                          return InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => showBazaarImagePreviewDialog(
                              context,
                              imageUrl: heroUrl,
                              title: story.localizedTitle(strings.languageCode),
                              subtitle: areaLabel,
                            ),
                            child: BazaarImage(
                              imageUrl: heroUrl,
                              width: double.infinity,
                              height: bannerHeight,
                              borderRadius: 14,
                              fit: BoxFit.cover,
                              fallbackIcon: Icons.storefront_rounded,
                            ),
                          );
                        }
                        return Container(
                          height: bannerHeight,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            gradient: const LinearGradient(
                              colors: [Color(0xFF6415BD), Color(0xFF3E0B7A)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.storefront_rounded,
                            size: 52,
                            color: Colors.white,
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.primarySoft,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    areaLabel,
                                    style: const TextStyle(
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                Text(
                                  AppFormatters.formatRelativeTime(
                                    story.createdAt,
                                    languageCode: strings.languageCode,
                                  ),
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              story.localizedTitle(strings.languageCode),
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineSmall
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            if (story.summary.trim().isNotEmpty &&
                                story.content.trim().isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                story.summary,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyLarge
                                    ?.copyWith(
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                              ),
                            ],
                            if (bodyText.trim().isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Text(
                                bodyText,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(height: 1.55),
                              ),
                            ],
                            if (story.youtubeUrl.trim().isNotEmpty) ...[
                              const SizedBox(height: 16),
                              OutlinedButton.icon(
                                onPressed: () => launchTutorialVideo(
                                  context,
                                  youtubeUrl: story.youtubeUrl,
                                  strings: strings,
                                ),
                                icon: const Icon(
                                  Icons.play_circle_outline_rounded,
                                ),
                                label: Text(strings.watchVideo),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (story.linkedShopId.trim().isNotEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    border: Border(
                      top: BorderSide(color: Color(0xFFE7E2F0)),
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: SizedBox(
                      height: 48,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.secondary,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () =>
                            context.push('/shops/${story.linkedShopId}'),
                        icon: const Icon(Icons.storefront_rounded, size: 20),
                        label: Text(
                          strings.visitShop,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Customer screen listing all published "How to Use" YouTube video tutorials.
class CustomerTutorialsScreen extends ConsumerWidget {
  const CustomerTutorialsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    final videosAsync = ref.watch(howToUseVideosProvider);
    final selectedAreaId = ref.watch(selectedAreaIdProvider);
    final allBanners =
        ref.watch(activeBannersProvider).value ?? const <AdBanner>[];
    final topBanners = allBanners
        .where((b) =>
            b.placement == BannerPlacement.tutorialsTop &&
            (b.areaId.isEmpty ||
                b.areaId == 'all' ||
                selectedAreaId == 'all' ||
                b.areaId == selectedAreaId))
        .toList(growable: false);

    return Center(
      child: ConstrainedBox(
        constraints:
            const BoxConstraints(maxWidth: AppBreakpoints.maxContentWidth),
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(howToUseVideosProvider);
            ref.invalidate(activeBannersProvider);
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 92),
            children: [
              for (final banner in topBanners) ...[
                InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () {
                    switch (banner.targetType) {
                      case BannerTargetType.category:
                        context.go(banner.targetId.isNotEmpty
                            ? '/categories?id=${Uri.encodeQueryComponent(banner.targetId)}'
                            : '/categories');
                      case BannerTargetType.shop:
                        if (banner.targetId.isNotEmpty) {
                          context.push('/shops/${banner.targetId}');
                        } else {
                          context.go('/shops');
                        }
                      case BannerTargetType.search:
                        final q = banner.targetId.isNotEmpty
                            ? banner.targetId
                            : banner.title;
                        context.go('/search?q=${Uri.encodeQueryComponent(q)}');
                      case BannerTargetType.none:
                        break;
                    }
                  },
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: SizedBox(
                      height: 150,
                      width: double.infinity,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (banner.imageUrl.trim().isNotEmpty)
                            BazaarImage(
                              imageUrl: banner.imageUrl,
                              borderRadius: 0,
                              fit: BoxFit.cover,
                              fallbackIcon: Icons.ondemand_video_rounded,
                            )
                          else
                            Container(
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Color(0xFF6415BD),
                                    Color(0xFF3E0B7A),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                              ),
                            ),
                          Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  const Color(0xFF3E0888)
                                      .withValues(alpha: 0.88),
                                  const Color(0xFF3E0888)
                                      .withValues(alpha: 0.25),
                                ],
                                begin: Alignment.bottomLeft,
                                end: Alignment.topRight,
                              ),
                            ),
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                if (banner.badgeText.trim().isNotEmpty) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.lime,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      banner.badgeText,
                                      style: const TextStyle(
                                        color: Color(0xFF111827),
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                ],
                                Text(
                                  banner.localizedTitle(strings.languageCode),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                if (banner
                                    .localizedSubtitle(strings.languageCode)
                                    .isNotEmpty) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    banner.localizedSubtitle(
                                      strings.languageCode,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              videosAsync.when(
                loading: () => AppLoadingState(message: strings.loading),
                error: (err, _) => AppEmptyState(
                  icon: Icons.error_outline_rounded,
                  title: strings.isHindi
                      ? 'गाइड लोड नहीं हो सके।'
                      : 'Could not load video guides.',
                  subtitle: '$err',
                ),
                data: (videos) {
                  if (videos.isEmpty) {
                    return AppEmptyState(
                      icon: Icons.ondemand_video_rounded,
                      title: strings.isHindi
                          ? 'अभी कोई वीडियो गाइड उपलब्ध नहीं है'
                          : 'No video guides published yet',
                      subtitle: strings.isHindi
                          ? 'एडमिन जल्द ही "ऐप कैसे चलाएं" वीडियो जोड़ेंगे।'
                          : 'Tutorials for using Naurangia Bazaar will appear here soon.',
                    );
                  }

                  return Column(
                    children: [
                      for (var i = 0; i < videos.length; i++) ...[
                        if (i > 0) const SizedBox(height: 14),
                        _TutorialVideoCard(
                          item: videos[i],
                          strings: strings,
                        ),
                      ],
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TutorialVideoCard extends StatelessWidget {
  const _TutorialVideoCard({
    required this.item,
    required this.strings,
  });

  final BazaarFeedItem item;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: item.youtubeUrl.trim().isEmpty
            ? null
            : () => launchTutorialVideo(
                  context,
                  youtubeUrl: item.youtubeUrl,
                  strings: strings,
                ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              YoutubeThumbnailPreview(
                youtubeUrl: item.youtubeUrl,
                fallbackImageUrl: item.imageUrl,
                height: 185,
                borderRadius: 14,
              ),
              const SizedBox(height: 12),
              Text(
                item.localizedTitle(strings.languageCode),
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              if (item.summary.trim().isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  item.summary,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: AppColors.textSecondary),
                ),
              ],
              if (item.content.trim().isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  item.content,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: item.youtubeUrl.trim().isEmpty
                      ? null
                      : () => launchTutorialVideo(
                            context,
                            youtubeUrl: item.youtubeUrl,
                            strings: strings,
                          ),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(strings.watchVideo),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Customer screen showing all Local Updates with area toggle ("My Area" / "All").
class CustomerLocalUpdatesScreen extends ConsumerStatefulWidget {
  const CustomerLocalUpdatesScreen({super.key});

  @override
  ConsumerState<CustomerLocalUpdatesScreen> createState() =>
      _CustomerLocalUpdatesScreenState();
}

class _CustomerLocalUpdatesScreenState
    extends ConsumerState<CustomerLocalUpdatesScreen> {
  bool _onlySelectedArea = true;

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final updatesAsync = ref.watch(localUpdatesProvider);
    final selectedAreaId = ref.watch(selectedAreaIdProvider);
    final areas = ref.watch(activeAreasProvider).value ?? const <MarketArea>[];
    final selectedAreaObj =
        areas.where((a) => a.areaId == selectedAreaId).firstOrNull;
    final areaLabel = selectedAreaObj != null
        ? (strings.isHindi && selectedAreaObj.nameHi.isNotEmpty
            ? selectedAreaObj.nameHi
            : selectedAreaObj.nameEn)
        : selectedAreaId;

    return Center(
      child: ConstrainedBox(
        constraints:
            const BoxConstraints(maxWidth: AppBreakpoints.maxContentWidth),
        child: RefreshIndicator(
          onRefresh: () async => ref.invalidate(localUpdatesProvider),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 92),
            children: [
              Text(
                strings.localUpdatesTitle,
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                strings.localUpdatesSubtitle,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: Text(
                      strings.isHindi
                          ? '$areaLabel और सामान्य'
                          : '$areaLabel & All',
                    ),
                    selected: _onlySelectedArea,
                    onSelected: (_) => setState(() => _onlySelectedArea = true),
                  ),
                  ChoiceChip(
                    label: Text(
                      strings.isHindi ? 'सभी क्षेत्र' : 'All Areas',
                    ),
                    selected: !_onlySelectedArea,
                    onSelected: (_) =>
                        setState(() => _onlySelectedArea = false),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              updatesAsync.when(
                loading: () => AppLoadingState(message: strings.loading),
                error: (err, _) => AppEmptyState(
                  icon: Icons.error_outline_rounded,
                  title: strings.isHindi
                      ? 'अपडेट लोड नहीं हो सके।'
                      : 'Could not load bazaar updates.',
                  subtitle: '$err',
                ),
                data: (all) {
                  final filtered = _onlySelectedArea
                      ? all
                          .where((u) => u.matchesArea(selectedAreaId))
                          .toList()
                      : all;

                  if (filtered.isEmpty) {
                    return AppEmptyState(
                      icon: Icons.campaign_outlined,
                      title: strings.isHindi
                          ? 'अभी कोई बाज़ार अपडेट नहीं है'
                          : 'No local bazaar updates yet',
                      subtitle: strings.isHindi
                          ? 'नए दुकानों और बाज़ार की जानकारी यहाँ दिखेगी।'
                          : 'Newly opened shops and local market announcements will appear here.',
                    );
                  }

                  return Column(
                    children: [
                      for (var i = 0; i < filtered.length; i++) ...[
                        if (i > 0) const SizedBox(height: 10),
                        LocalUpdateCard(
                          item: filtered[i],
                          strings: strings,
                          onTap: () => showLocalUpdateDetailSheet(
                            context,
                            item: filtered[i],
                            strings: strings,
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
