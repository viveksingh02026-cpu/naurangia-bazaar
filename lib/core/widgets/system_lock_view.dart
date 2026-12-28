import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';

class SystemLockView extends StatelessWidget {
  const SystemLockView({
    super.key,
    required this.isForceUpdate,
    required this.message,
    this.minAppVersion = '',
    this.showAdminSignInLink = true,
  });

  final bool isForceUpdate;
  final String message;
  final String minAppVersion;
  final bool showAdminSignInLink;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircleAvatar(
                        radius: 32,
                        backgroundColor: isForceUpdate
                            ? AppColors.orangeSoft
                            : AppColors.primarySoft,
                        child: Icon(
                          isForceUpdate
                              ? Icons.system_update_rounded
                              : Icons.engineering_rounded,
                          size: 32,
                          color: isForceUpdate
                              ? AppColors.orangeDark
                              : AppColors.primary,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        isForceUpdate
                            ? 'App Update Required'
                            : 'Scheduled Maintenance',
                        style: Theme.of(context)
                            .textTheme
                            .headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w800),
                        textAlign: TextAlign.center,
                      ),
                      if (isForceUpdate && minAppVersion.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Minimum version required: v$minAppVersion',
                          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                color: AppColors.orangeDark,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Text(
                        message,
                        style: Theme.of(context).textTheme.bodyMedium,
                        textAlign: TextAlign.center,
                      ),
                      if (showAdminSignInLink) ...[
                        const SizedBox(height: 20),
                        TextButton.icon(
                          onPressed: () => context.go('/login'),
                          icon: const Icon(Icons.admin_panel_settings_outlined,
                              size: 18),
                          label: const Text('Staff / Admin Sign In'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class GlobalAnnouncementBar extends StatelessWidget {
  const GlobalAnnouncementBar({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    if (text.trim().isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      color: AppColors.primary,
      child: Row(
        children: [
          const Icon(Icons.campaign_rounded, size: 18, color: Colors.white),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text.trim(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
