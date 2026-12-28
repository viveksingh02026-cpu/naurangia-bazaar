import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';

class FeatureGate extends ConsumerWidget {
  const FeatureGate({
    super.key,
    required this.featureKey,
    required this.child,
    this.areaId,
    this.shopId,
    this.fallback,
    this.showDisabledNotice = false,
    this.disabledNoticeOverride,
  });

  final String featureKey;
  final Widget child;
  final String? areaId;
  final String? shopId;
  final Widget? fallback;
  final bool showDisabledNotice;
  final String? disabledNoticeOverride;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controls = ref.watch(uiControlsProvider).valueOrNull ??
        UiControlsConfig.defaults();
    final enabled = controls.isFeatureEnabled(
      featureKey,
      areaId: areaId,
      shopId: shopId,
    );
    if (enabled) return child;
    if (fallback != null) return fallback!;
    if (!showDisabledNotice) return const SizedBox.shrink();

    final msg = disabledNoticeOverride ??
        controls.noticeFor(featureKey, areaId: areaId);
    return _DisabledFeatureNoticeBanner(message: msg);
  }
}

class RoleGate extends ConsumerWidget {
  const RoleGate({
    super.key,
    required this.allowedRoles,
    required this.child,
    this.fallback,
  });

  final Set<UserRole> allowedRoles;
  final Widget child;
  final Widget? fallback;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProfileProvider).valueOrNull;
    if (user == null || !user.isActive || user.isStaffSuspended) {
      return fallback ?? const SizedBox.shrink();
    }
    if (user.isSuperAdmin && allowedRoles.contains(UserRole.superAdmin)) {
      return child;
    }
    if (allowedRoles.contains(user.role)) {
      return child;
    }
    return fallback ?? const SizedBox.shrink();
  }
}

class PermissionGate extends ConsumerWidget {
  const PermissionGate({
    super.key,
    required this.permissionKey,
    required this.child,
    this.areaId,
    this.fallback,
    this.readOnlyChild,
  });

  final String permissionKey;
  final Widget child;
  final String? areaId;
  final Widget? fallback;

  /// Optional locked/read-only alternative rendered when permission is missing.
  final Widget? readOnlyChild;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProfileProvider).valueOrNull;
    if (user == null || !user.isAdmin) {
      return fallback ?? const SizedBox.shrink();
    }
    final hasPerm = user.hasPermission(permissionKey);
    final hasArea = areaId == null || user.canAccessArea(areaId!);
    if (hasPerm && hasArea) {
      return child;
    }
    if (readOnlyChild != null) return readOnlyChild!;
    return fallback ?? const SizedBox.shrink();
  }
}

class _DisabledFeatureNoticeBanner extends StatelessWidget {
  const _DisabledFeatureNoticeBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.colorScheme.outlineVariant,
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 18,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
