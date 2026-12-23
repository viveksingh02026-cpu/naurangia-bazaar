import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/config/app_config.dart';
import 'package:naurangia_bazaar/core/config/web_host_normalizer.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/repositories/repositories.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:url_launcher/url_launcher.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _submitting = false;
  String? _errorMessage;
  bool _showEmbeddedPopupFallback = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleEmailLogin() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _submitting = true;
      _errorMessage = null;
      _showEmbeddedPopupFallback = false;
    });
    try {
      final profile =
          await ref.read(authRepositoryProvider).signInWithEmailAndPassword(
                email: _emailController.text.trim(),
                password: _passwordController.text,
              );
      if (!mounted) return;
      _navigateForProfile(profile);
    } on AuthActionException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  Future<void> _handleGoogleSignIn() async {
    setState(() {
      _submitting = true;
      _errorMessage = null;
      _showEmbeddedPopupFallback = false;
    });
    try {
      final profile = await ref.read(authRepositoryProvider).signInWithGoogle();
      if (!mounted) return;
      _navigateForProfile(profile);
    } on AuthActionException catch (e) {
      if (!mounted) return;
      final popupIssue = e.code == 'popup-blocked' ||
          e.code == 'popup-closed-by-user' ||
          e.code == 'cancelled-popup-request' ||
          e.code == 'unauthorized-domain' ||
          (kIsWeb && isEmbeddedIframe());
      setState(() {
        _errorMessage = e.message;
        _showEmbeddedPopupFallback = popupIssue;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
        _showEmbeddedPopupFallback = kIsWeb && isEmbeddedIframe();
      });
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  void _navigateForProfile(AppUser? profile) {
    if (profile == null || !profile.isActive) {
      context.go('/account-status');
      return;
    }
    if (profile.isAdmin) {
      context.go('/admin');
      return;
    }
    if (profile.isVerifiedSeller) {
      context.go('/seller');
      return;
    }
    context.go('/account-status');
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final embeddedPreview = kIsWeb && isEmbeddedIframe();
    final browserUrl = currentBrowserUrl();

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go('/'),
          tooltip: strings.home,
        ),
        title: Text(strings.staffLogin),
        actions: [
          TextButton(
            onPressed: () => ref.read(localeProvider.notifier).toggle(),
            child: Text(strings.isHindi ? 'English' : 'हिन्दी'),
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.primarySoft,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.storefront_rounded,
                              color: AppColors.primary,
                              size: 28,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppConfig.brandName,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                                Text(
                                  strings.isHindi
                                      ? 'दुकानदार और एडमिन पोर्टल'
                                      : 'Seller & Admin Portal',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceMuted,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          strings.isHindi
                              ? 'ग्राहकों को दुकानें और दाम देखने के लिए लॉगिन की आवश्यकता नहीं है। यह लॉगिन केवल पंजीकृत दुकानदारों और एडमिन के लिए है।'
                              : 'Customers can browse shops and compare prices without signing in. Sign in here with your assigned seller or admin credentials.',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: AppColors.textSecondary,
                              ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      if (_errorMessage != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.outOfStockBg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: AppColors.outOfStock.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.error_outline_rounded,
                                color: AppColors.outOfStock,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _errorMessage!,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(color: AppColors.outOfStock),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      TextFormField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        enabled: !_submitting,
                        decoration: InputDecoration(
                          labelText: strings.isHindi ? 'ईमेल' : 'Email',
                          prefixIcon: const Icon(Icons.email_outlined),
                        ),
                        validator: (value) {
                          final v = value?.trim() ?? '';
                          if (v.isEmpty || !v.contains('@')) {
                            return strings.isHindi
                                ? 'कृपया सही ईमेल दर्ज करें'
                                : 'Enter a valid email address';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        autofillHints: const [AutofillHints.password],
                        enabled: !_submitting,
                        onFieldSubmitted: (_) => _handleEmailLogin(),
                        decoration: InputDecoration(
                          labelText: strings.isHindi ? 'पासवर्ड' : 'Password',
                          prefixIcon: const Icon(Icons.lock_outline_rounded),
                          suffixIcon: IconButton(
                            onPressed: () {
                              setState(() {
                                _obscurePassword = !_obscurePassword;
                              });
                            },
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),
                        validator: (value) {
                          if ((value ?? '').isEmpty) {
                            return strings.isHindi
                                ? 'पासवर्ड आवश्यक है'
                                : 'Password is required';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 18),
                      FilledButton(
                        onPressed: _submitting ? null : _handleEmailLogin,
                        child: _submitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(strings.isHindi ? 'साइन इन करें' : 'Sign In'),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          const Expanded(child: Divider()),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Text(
                              strings.isHindi ? 'या' : 'OR',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(color: AppColors.textMuted),
                            ),
                          ),
                          const Expanded(child: Divider()),
                        ],
                      ),
                      const SizedBox(height: 14),
                      OutlinedButton.icon(
                        onPressed: _submitting ? null : _handleGoogleSignIn,
                        icon: const Icon(Icons.login_rounded),
                        label: const Text('Sign in with Google'),
                      ),
                      if ((embeddedPreview || _showEmbeddedPopupFallback) &&
                          browserUrl.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        TextButton.icon(
                          onPressed: () {
                            launchUrl(
                              Uri.parse(browserUrl),
                              mode: LaunchMode.externalApplication,
                            );
                          },
                          icon: const Icon(Icons.open_in_new_rounded, size: 18),
                          label: const Text('Open in Browser to Sign In'),
                        ),
                      ],
                      const SizedBox(height: 12),
                      TextButton(
                        onPressed: _submitting ? null : () => context.go('/'),
                        child: Text(
                          strings.isHindi
                              ? 'नौरंगिया बाज़ार कैटलॉग पर वापस जाएँ'
                              : 'Browse Naurangia Bazaar as Customer',
                        ),
                      ),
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
