import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/config/app_config.dart';
import 'package:naurangia_bazaar/core/config/web_host_normalizer.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/repositories/repositories.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:url_launcher/url_launcher.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({
    super.key,
    this.nextPath,
    this.initialRegister = false,
  });

  final String? nextPath;
  final bool initialRegister;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  late bool _isRegisterMode;
  bool _obscurePassword = true;
  bool _submitting = false;
  String? _errorMessage;
  bool _showEmbeddedPopupFallback = false;

  @override
  void initState() {
    super.initState();
    _isRegisterMode = widget.initialRegister;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleEmailSubmit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _submitting = true;
      _errorMessage = null;
      _showEmbeddedPopupFallback = false;
    });
    try {
      final authRepo = ref.read(authRepositoryProvider);
      final AppUser? profile;
      if (_isRegisterMode) {
        profile = await authRepo.registerCustomerWithEmailAndPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text,
          displayName: _nameController.text.trim(),
          phone: _phoneController.text.trim(),
        );
      } else {
        profile = await authRepo.signInWithEmailAndPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
      }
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
      final profile = await ref
          .read(authRepositoryProvider)
          .signInWithGoogle(createCustomerIfMissing: true);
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

  String _resolveCustomerTarget() {
    final next = widget.nextPath?.trim();
    if (next != null &&
        next.startsWith('/') &&
        !next.startsWith('//') &&
        !next.startsWith('/login') &&
        !next.startsWith('/admin') &&
        !next.startsWith('/seller') &&
        !next.startsWith('/account-status')) {
      return next;
    }
    return '/';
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
    if (profile.isCustomer) {
      context.go(_resolveCustomerTarget());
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
        title: Text(strings.accountLogin),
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
            constraints: const BoxConstraints(maxWidth: 460),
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
                                      ? 'ग्राहक, दुकानदार व एडमिन खाता'
                                      : 'Naurangia Bazaar Account',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                          color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SegmentedButton<bool>(
                        segments: [
                          ButtonSegment<bool>(
                            value: false,
                            icon: const Icon(Icons.login_rounded, size: 17),
                            label: Text(
                              strings.isHindi ? 'साइन इन' : 'Sign In',
                            ),
                          ),
                          ButtonSegment<bool>(
                            value: true,
                            icon:
                                const Icon(Icons.person_add_outlined, size: 17),
                            label: Text(
                              strings.isHindi ? 'नया खाता' : 'Create Account',
                            ),
                          ),
                        ],
                        selected: <bool>{_isRegisterMode},
                        onSelectionChanged: _submitting
                            ? null
                            : (selection) {
                                setState(() {
                                  _isRegisterMode = selection.first;
                                  _errorMessage = null;
                                  _formKey.currentState?.reset();
                                });
                              },
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceMuted,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          _isRegisterMode
                              ? (strings.isHindi
                                  ? 'नया ग्राहक खाता बनाएँ ताकि आप सामान अपनी टोकरी में सेव व मार्क कर सकें। दुकानदार अपने असाइन किए गए ईमेल से लॉगिन करें।'
                                  : 'Create a free customer account to save & mark products in your Basket across devices. Sellers and Admin sign in under "Sign In".')
                              : (strings.isHindi
                                  ? 'सामान को टोकरी में सेव करने के लिए ग्राहक अपने खाते से साइन इन करें, या दुकानदार/एडमिन अपनी लॉगिन आईडी से प्रवेश करें।'
                                  : 'Shoppers can sign in to sync their saved Basket, and shopkeepers/admin sign in here with their assigned credentials.'),
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      if (_errorMessage != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.outOfStockBg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color:
                                  AppColors.outOfStock.withValues(alpha: 0.35),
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
                      if (_isRegisterMode) ...[
                        TextFormField(
                          controller: _nameController,
                          textCapitalization: TextCapitalization.words,
                          autofillHints: const [AutofillHints.name],
                          enabled: !_submitting,
                          decoration: InputDecoration(
                            labelText:
                                strings.isHindi ? 'पूरा नाम *' : 'Full Name *',
                            prefixIcon:
                                const Icon(Icons.badge_outlined),
                          ),
                          validator: (value) {
                            final v = value?.trim() ?? '';
                            if (v.isEmpty) {
                              return strings.isHindi
                                  ? 'कृपया अपना नाम दर्ज करें'
                                  : 'Enter your name';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          autofillHints: const [AutofillHints.telephoneNumber],
                          enabled: !_submitting,
                          decoration: InputDecoration(
                            labelText: strings.isHindi
                                ? 'मोबाइल नंबर (वैकल्पिक)'
                                : 'Phone Number (optional)',
                            prefixIcon: const Icon(Icons.phone_outlined),
                          ),
                          validator: (value) {
                            final v = value?.trim() ?? '';
                            if (v.isNotEmpty && v.length < 7) {
                              return strings.isHindi
                                  ? 'कम से कम 7 अंक दर्ज करें'
                                  : 'Enter a valid phone number';
                            }
                            return null;
                          },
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
                        autofillHints: _isRegisterMode
                            ? const [AutofillHints.newPassword]
                            : const [AutofillHints.password],
                        enabled: !_submitting,
                        onFieldSubmitted: _isRegisterMode
                            ? null
                            : (_) => _handleEmailSubmit(),
                        decoration: InputDecoration(
                          labelText: _isRegisterMode
                              ? (strings.isHindi
                                  ? 'पासवर्ड (कम से कम 6 अक्षर)'
                                  : 'Password (min 6 chars)')
                              : (strings.isHindi ? 'पासवर्ड' : 'Password'),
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
                          final v = value ?? '';
                          if (v.isEmpty) {
                            return strings.isHindi
                                ? 'पासवर्ड आवश्यक है'
                                : 'Password is required';
                          }
                          if (_isRegisterMode && v.length < 6) {
                            return strings.isHindi
                                ? 'कम से कम 6 अक्षर का पासवर्ड रखें'
                                : 'Password must be at least 6 characters';
                          }
                          return null;
                        },
                      ),
                      if (_isRegisterMode) ...[
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _confirmPasswordController,
                          obscureText: _obscurePassword,
                          enabled: !_submitting,
                          onFieldSubmitted: (_) => _handleEmailSubmit(),
                          decoration: InputDecoration(
                            labelText: strings.isHindi
                                ? 'पासवर्ड की पुष्टि करें'
                                : 'Confirm Password',
                            prefixIcon:
                                const Icon(Icons.lock_reset_rounded),
                          ),
                          validator: (value) {
                            if (!_isRegisterMode) return null;
                            if (value != _passwordController.text) {
                              return strings.isHindi
                                  ? 'पासवर्ड मेल नहीं खा रहे हैं'
                                  : 'Passwords do not match';
                            }
                            return null;
                          },
                        ),
                      ],
                      const SizedBox(height: 18),
                      FilledButton(
                        onPressed: _submitting ? null : _handleEmailSubmit,
                        child: _submitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                _isRegisterMode
                                    ? (strings.isHindi
                                        ? 'ग्राहक खाता बनाएँ'
                                        : 'Create Customer Account')
                                    : (strings.isHindi
                                        ? 'साइन इन करें'
                                        : 'Sign In'),
                              ),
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
                        label: Text(
                          strings.isHindi
                              ? 'Google से जारी रखें'
                              : 'Sign in with Google',
                        ),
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
                              ? 'बिना लॉगिन के बाज़ार देखें'
                              : 'Browse Naurangia Bazaar without signing in',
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
