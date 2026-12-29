import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/config/app_config.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:url_launcher/url_launcher.dart';

/// Shows an in-app confirmation dialog to permanently delete the signed-in
/// user's Firebase Auth + Firestore account, complying with Google Play's
/// Account Deletion requirement.
Future<void> showDeleteAccountDialog({
  required BuildContext context,
  required WidgetRef ref,
  required bool requiresPassword,
}) async {
  final strings = ref.read(appStringsProvider);
  final passwordCtrl = TextEditingController();
  var deleting = false;
  var obscure = true;
  String? errorMessage;

  await showDialog<void>(
    context: context,
    useRootNavigator: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) {
        return AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.delete_forever_rounded, color: AppColors.red),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  strings.isHindi
                      ? 'अपना खाता हमेशा के लिए हटाएँ?'
                      : 'Delete Account Permanently?',
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  strings.isHindi
                      ? 'यह क्रिया वापस नहीं हो सकती। आपका लॉगिन खाता, प्रोफ़ाइल और सेव किया गया कार्ट हमेशा के लिए हटा दिया जाएगा।'
                      : 'This action cannot be undone. Your login credentials, profile record, and saved Cart checklist will be permanently deleted.',
                  style: Theme.of(ctx)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: AppColors.textSecondary, height: 1.45),
                ),
                if (requiresPassword) ...[
                  const SizedBox(height: 14),
                  TextField(
                    controller: passwordCtrl,
                    obscureText: obscure,
                    decoration: InputDecoration(
                      labelText: strings.isHindi
                          ? 'अपना वर्तमान पासवर्ड दर्ज करें'
                          : 'Enter Current Password',
                      prefixIcon: const Icon(Icons.lock_outline_rounded),
                      suffixIcon: IconButton(
                        icon: Icon(
                          obscure
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                        onPressed: () => setDialogState(() => obscure = !obscure),
                      ),
                    ),
                  ),
                ],
                if (errorMessage != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.redSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      errorMessage!,
                      style: const TextStyle(
                        color: AppColors.red,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                TextButton.icon(
                  onPressed: () => launchUrl(
                    Uri.parse(AppConfig.accountDeletionUrl),
                    mode: LaunchMode.externalApplication,
                  ),
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: Text(
                    strings.isHindi
                        ? 'वेब द्वारा खाता हटाने की जानकारी देखें'
                        : 'View Web Deletion Instructions',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: deleting ? null : () => Navigator.of(ctx).pop(),
              child: Text(strings.cancel),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.red),
              onPressed: deleting
                  ? null
                  : () async {
                      if (requiresPassword && passwordCtrl.text.trim().isEmpty) {
                        setDialogState(() {
                          errorMessage = strings.isHindi
                              ? 'कृपया अपना पासवर्ड दर्ज करें।'
                              : 'Please enter your current password.';
                        });
                        return;
                      }
                      setDialogState(() {
                        deleting = true;
                        errorMessage = null;
                      });
                      try {
                        await ref.read(authRepositoryProvider).deleteOwnAccount(
                              currentPassword: requiresPassword
                                  ? passwordCtrl.text
                                  : null,
                            );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                strings.isHindi
                                    ? 'आपका खाता हमेशा के लिए हटा दिया गया है।'
                                    : 'Your account has been permanently deleted.',
                              ),
                            ),
                          );
                          context.go('/');
                        }
                      } catch (e) {
                        if (ctx.mounted) {
                          setDialogState(() {
                            deleting = false;
                            errorMessage = e.toString();
                          });
                        }
                      }
                    },
              child: Text(
                deleting
                    ? (strings.isHindi ? 'हटा रहे हैं...' : 'Deleting...')
                    : (strings.isHindi
                        ? 'हमेशा के लिए हटाएँ'
                        : 'Delete Permanently'),
              ),
            ),
          ],
        );
      },
    ),
  );
  passwordCtrl.dispose();
}
