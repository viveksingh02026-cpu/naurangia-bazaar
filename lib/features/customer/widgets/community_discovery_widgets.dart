import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/core/utils/youtube_utils.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image.dart';
import 'package:naurangia_bazaar/features/customer/widgets/basket_action_button.dart';

/// Displays an auto-resolved YouTube video thumbnail (`hqdefault.jpg`) with
/// fallback to a custom image URL or branded placeholder and an optional play
/// button overlay.
class YoutubeThumbnailPreview extends StatelessWidget {
  const YoutubeThumbnailPreview({
    super.key,
    required this.youtubeUrl,
    this.fallbackImageUrl = '',
    this.width = double.infinity,
    this.height = 176,
    this.borderRadius = 14,
    this.showPlayOverlay = true,
  });

  final String youtubeUrl;
  final String fallbackImageUrl;
  final double width;
  final double height;
  final double borderRadius;
  final bool showPlayOverlay;

  @override
  Widget build(BuildContext context) {
    final ytThumb = YoutubeUtils.thumbnailUrl(youtubeUrl) ?? '';
    final resolvedUrl = ytThumb.isNotEmpty ? ytThumb : fallbackImageUrl.trim();

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: SizedBox(
        width: width,
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (resolvedUrl.isNotEmpty)
              BazaarImage(
                imageUrl: resolvedUrl,
                width: width,
                height: height,
                borderRadius: borderRadius,
                fallbackIcon: Icons.ondemand_video_rounded,
              )
            else
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF6415BD), Color(0xFF3E0B7A)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.ondemand_video_rounded,
                  size: 46,
                  color: Colors.white70,
                ),
              ),
            if (showPlayOverlay)
              Center(
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.62),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.85),
                      width: 1.5,
                    ),
                  ),
                  child: const Icon(
                    Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Opens a YouTube video via [YoutubeUtils.launchYoutubeUrl] and reports any
/// launch failure via a localized SnackBar.
Future<void> launchTutorialVideo(
  BuildContext context, {
  required String youtubeUrl,
  required AppStrings strings,
}) async {
  final launched = await YoutubeUtils.launchYoutubeUrl(youtubeUrl);
  if (!launched && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          strings.isHindi
              ? 'वीडियो लिंक नहीं खुल सका। कृपया पुनः प्रयास करें।'
              : 'Could not open video link. Please try again.',
        ),
      ),
    );
  }
}

/// Home section displaying "Shop of the Day" and "Product of the Day" below the
/// promo banner slider. Hides cleanly when neither highlight is active.
class DailySpotlightSection extends ConsumerWidget {
  const DailySpotlightSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final spotlight = ref.watch(dailySpotlightProvider).value;
    if (spotlight == null || !spotlight.hasAnyActive) {
      return const SizedBox.shrink();
    }

    final strings = ref.watch(appStringsProvider);
    final shops = ref.watch(publicShopsProvider).value ?? const <Shop>[];
    final products =
        ref.watch(publicProductsProvider).value ?? const <Product>[];

    final shopSpotlight = spotlight.shopOfTheDay;
    final productSpotlight = spotlight.productOfTheDay;

    final liveProduct = productSpotlight.isDisplayable
        ? products
            .where((p) => p.productId == productSpotlight.productId)
            .firstOrNull
        : null;
    final liveShop = productSpotlight.isDisplayable
        ? shops
            .where((s) => s.shopId == productSpotlight.shopId)
            .firstOrNull
        : null;

    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  size: 18,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  strings.todaysHighlights,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final twoColumn = constraints.maxWidth >= 680 &&
                  shopSpotlight.isDisplayable &&
                  productSpotlight.isDisplayable;

              final shopCard = shopSpotlight.isDisplayable
                  ? _ShopOfTheDayCard(
                      spotlight: shopSpotlight,
                      strings: strings,
                    )
                  : null;
              final productCard = productSpotlight.isDisplayable
                  ? _ProductOfTheDayCard(
                      spotlight: productSpotlight,
                      liveProduct: liveProduct,
                      liveShop: liveShop,
                      strings: strings,
                    )
                  : null;

              if (twoColumn && shopCard != null && productCard != null) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: shopCard),
                    const SizedBox(width: 12),
                    Expanded(child: productCard),
                  ],
                );
              }

              return Column(
                children: [
                  ?shopCard,
                  if (shopCard != null && productCard != null)
                    const SizedBox(height: 10),
                  ?productCard,
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ShopOfTheDayCard extends StatelessWidget {
  const _ShopOfTheDayCard({
    required this.spotlight,
    required this.strings,
  });

  final SpotlightShop spotlight;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final tagline = spotlight.localizedTagline(strings.languageCode).trim();
    final introText = tagline.isNotEmpty ? tagline : strings.shopOfDayIntro;

    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: AppColors.primary.withValues(alpha: 0.22),
        ),
      ),
      child: InkWell(
        onTap: spotlight.shopId.trim().isEmpty
            ? null
            : () => context.push('/shops/${spotlight.shopId}'),
        child: Container(
          constraints: const BoxConstraints(minHeight: 115, maxHeight: 125),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppColors.primary.withValues(alpha: 0.08),
                Colors.white,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              BazaarImage(
                imageUrl: spotlight.imageUrl,
                width: 84,
                height: 96,
                borderRadius: 12,
                fit: BoxFit.cover,
                fallbackIcon: Icons.storefront_rounded,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          flex: 2,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              strings.shopOfTheDay,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        if (spotlight.area.trim().isNotEmpty) ...[
                          const SizedBox(width: 6),
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceMuted,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                spotlight.area,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      spotlight.shopName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context)
                          .textTheme
                          .titleSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      introText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                            fontSize: 11.5,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            strings.visitShop,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.arrow_forward_rounded,
                          size: 14,
                          color: AppColors.primary,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductOfTheDayCard extends StatelessWidget {
  const _ProductOfTheDayCard({
    required this.spotlight,
    required this.liveProduct,
    required this.liveShop,
    required this.strings,
  });

  final SpotlightProduct spotlight;
  final Product? liveProduct;
  final Shop? liveShop;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final discount = spotlight.discountPercent;
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: AppColors.secondary.withValues(alpha: 0.35),
        ),
      ),
      child: InkWell(
        onTap: spotlight.productId.trim().isEmpty
            ? null
            : () => context.push('/products/${spotlight.productId}'),
        child: Container(
          constraints: const BoxConstraints(minHeight: 115, maxHeight: 125),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppColors.secondary.withValues(alpha: 0.1),
                Colors.white,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              BazaarImage(
                imageUrl: spotlight.imageUrl,
                width: 84,
                height: 96,
                borderRadius: 12,
                fit: BoxFit.cover,
                fallbackIcon: Icons.shopping_bag_outlined,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.secondary,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              strings.productOfTheDay,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        if (discount > 0) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primarySoft,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '-$discount%',
                              style: const TextStyle(
                                color: AppColors.primary,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      spotlight.productName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context)
                          .textTheme
                          .titleSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    if (spotlight.shopName.trim().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        spotlight.area.trim().isNotEmpty
                            ? '${spotlight.shopName} • ${spotlight.area}'
                            : spotlight.shopName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppColors.textSecondary,
                              fontSize: 11.5,
                            ),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  AppFormatters.formatPrice(spotlight.price),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w900,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                              if (spotlight.hasDiscount) ...[
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    AppFormatters.formatPrice(
                                      spotlight.effectiveMrp,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppColors.textSecondary,
                                      decoration: TextDecoration.lineThrough,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (liveProduct != null)
                          BasketActionButton(
                            product: liveProduct!,
                            shop: liveShop,
                            strings: strings,
                            compact: true,
                          )
                        else
                          const Icon(
                            Icons.arrow_forward_rounded,
                            size: 16,
                            color: AppColors.secondary,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Horizontal circular/portrait story strip for "Seller Stories".
class SellerStoriesStrip extends ConsumerWidget {
  const SellerStoriesStrip({
    super.key,
    this.padding = const EdgeInsets.only(top: 18),
  });

  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stories =
        ref.watch(sellerStoriesProvider).value ?? const <BazaarFeedItem>[];
    if (stories.isEmpty) return const SizedBox.shrink();

    final strings = ref.watch(appStringsProvider);

    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.auto_stories_rounded,
                size: 19,
                color: AppColors.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  strings.sellerStories,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 122,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: stories.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final story = stories[index];
                final title = story.localizedTitle(strings.languageCode);
                return SizedBox(
                  width: 86,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => context.push(
                      '/stories/${story.feedId}',
                      extra: story,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(2.5),
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: [AppColors.primary, AppColors.secondary],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                            child: BazaarImage(
                              imageUrl: story.effectiveThumbnailUrl,
                              width: 60,
                              height: 60,
                              borderRadius: 30,
                              fallbackIcon: Icons.storefront_rounded,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: Theme.of(context)
                              .textTheme
                              .labelSmall
                              ?.copyWith(
                                fontWeight: FontWeight.w700,
                                height: 1.2,
                              ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact home screen card linking to YouTube tutorial guides (`/how-to-use`).
class CompactHowToUseCard extends ConsumerWidget {
  const CompactHowToUseCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    final videos =
        ref.watch(howToUseVideosProvider).value ?? const <BazaarFeedItem>[];

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Card(
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: AppColors.primary.withValues(alpha: 0.18),
          ),
        ),
        child: InkWell(
          onTap: () => context.push('/how-to-use'),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF6415BD), Color(0xFF3E0B7A)],
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.play_circle_filled_rounded,
                    color: Colors.white,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings.howToUseApp,
                        style: Theme.of(context)
                            .textTheme
                            .titleSmall
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        strings.howToUseSubtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                if (videos.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.secondary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${videos.length}',
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: 4),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.primary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Home screen section showing latest 3-5 local bazaar updates filtered by the
/// customer's selected area + `'all'`, with "See All" navigation to `/updates`.
class LocalUpdatesHomeSection extends ConsumerWidget {
  const LocalUpdatesHomeSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final updates = ref.watch(areaFilteredLocalUpdatesProvider);
    if (updates.isEmpty) return const SizedBox.shrink();

    final strings = ref.watch(appStringsProvider);
    final visible = updates.take(4).toList();

    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.campaign_rounded,
                size: 20,
                color: AppColors.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.localUpdatesTitle,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                    ),
                    Text(
                      strings.localUpdatesSubtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => context.push('/updates'),
                child: Text(strings.seeAll),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < visible.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            LocalUpdateCard(
              item: visible[i],
              strings: strings,
              onTap: () => showLocalUpdateDetailSheet(
                context,
                item: visible[i],
                strings: strings,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class LocalUpdateCard extends StatelessWidget {
  const LocalUpdateCard({
    super.key,
    required this.item,
    required this.strings,
    required this.onTap,
  });

  final BazaarFeedItem item;
  final AppStrings strings;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final thumbUrl = item.effectiveThumbnailUrl;
    final areaLabel = item.area.trim().isEmpty || item.area == 'all'
        ? (strings.isHindi ? 'पूरा बाज़ार' : 'All Areas')
        : item.area;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (thumbUrl.isNotEmpty)
                BazaarImage(
                  imageUrl: thumbUrl,
                  width: 64,
                  height: 64,
                  borderRadius: 12,
                  fallbackIcon: Icons.campaign_rounded,
                )
              else
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.campaign_rounded,
                    color: AppColors.primary,
                    size: 26,
                  ),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.secondary.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            areaLabel,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            AppFormatters.formatRelativeTime(
                              item.createdAt,
                              languageCode: strings.languageCode,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.localizedTitle(strings.languageCode),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context)
                          .textTheme
                          .titleSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    if (item.summary.trim().isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        item.summary,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: AppColors.textSecondary),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 4),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textSecondary,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shows full local update details in a clean modal bottom sheet with an
/// optional "Visit Shop" CTA and optional YouTube link.
Future<void> showLocalUpdateDetailSheet(
  BuildContext context, {
  required BazaarFeedItem item,
  required AppStrings strings,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    showDragHandle: true,
    builder: (sheetCtx) {
      final areaLabel = item.area.trim().isEmpty || item.area == 'all'
          ? (strings.isHindi ? 'पूरा बाज़ार' : 'All Areas')
          : item.area;
      final bodyText =
          item.content.trim().isNotEmpty ? item.content.trim() : item.summary;

      return SafeArea(
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.65,
          minChildSize: 0.4,
          maxChildSize: 0.92,
          builder: (ctx, scrollController) => ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            children: [
              if (item.imageUrl.trim().isNotEmpty) ...[
                LayoutBuilder(
                  builder: (ctx, constraints) => BazaarImage(
                    imageUrl: item.imageUrl,
                    width: double.infinity,
                    height: (constraints.maxWidth / 2.4).clamp(145.0, 155.0),
                    borderRadius: 14,
                    fit: BoxFit.cover,
                    fallbackIcon: Icons.campaign_rounded,
                  ),
                ),
                const SizedBox(height: 14),
              ],
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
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
                      item.createdAt,
                      languageCode: strings.languageCode,
                    ),
                    style: Theme.of(sheetCtx)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: AppColors.textSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                item.localizedTitle(strings.languageCode),
                style: Theme.of(sheetCtx)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              if (item.summary.trim().isNotEmpty &&
                  item.content.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  item.summary,
                  style: Theme.of(sheetCtx).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                      ),
                ),
              ],
              if (bodyText.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  bodyText,
                  style: Theme.of(sheetCtx)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(height: 1.5),
                ),
              ],
              const SizedBox(height: 18),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  if (item.youtubeUrl.trim().isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: () => launchTutorialVideo(
                        sheetCtx,
                        youtubeUrl: item.youtubeUrl,
                        strings: strings,
                      ),
                      icon: const Icon(Icons.play_circle_outline_rounded),
                      label: Text(strings.watchVideo),
                    ),
                  if (item.linkedShopId.trim().isNotEmpty)
                    FilledButton.icon(
                      onPressed: () {
                        Navigator.of(sheetCtx).pop();
                        context.push('/shops/${item.linkedShopId}');
                      },
                      icon: const Icon(Icons.storefront_rounded, size: 18),
                      label: Text(strings.visitShop),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}
