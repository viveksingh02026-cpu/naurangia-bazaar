import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/config/app_config.dart';
import 'package:naurangia_bazaar/core/config/auth_config.dart';
import 'package:naurangia_bazaar/core/config/web_host_normalizer.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/repositories/repositories.dart';
import 'package:naurangia_bazaar/core/services/bazaar_image_service.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image_picker_field.dart';
import 'package:url_launcher/url_launcher.dart';

enum _SignInMethod { password, otp }

enum _RegisterRole { customer, seller }

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({
    super.key,
    this.nextPath,
    this.initialRegister = false,
    @visibleForTesting this.enablePhoneOtpOverride,
  });

  final String? nextPath;
  final bool initialRegister;
  final bool? enablePhoneOtpOverride;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  bool get _enablePhoneOtp =>
      widget.enablePhoneOtpOverride ?? kEnablePhoneOtpLogin;
  final _formKey = GlobalKey<FormState>();

  // Common / Sign-In Controllers
  final _identifierCtrl = TextEditingController(); // Mobile or Email
  final _passwordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();
  final _otpCodeCtrl = TextEditingController();

  // Customer Registration Controllers
  final _fullNameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _optionalEmailCtrl = TextEditingController();

  // Seller Registration Controllers
  final _shopNameCtrl = TextEditingController();
  final _shopAddressCtrl = TextEditingController();
  final _shopPhotoCtrl = TextEditingController();
  final _doc1Ctrl = TextEditingController();
  final _doc2Ctrl = TextEditingController();

  late bool _isRegisterMode;
  _SignInMethod _signInMethod = _SignInMethod.password;
  _RegisterRole _registerRole = _RegisterRole.customer;
  String _selectedAreaId = AppConfig.defaultAreas.first.id;
  String _selectedCategoryId = 'cat-grocery';
  bool _showSecondDoc = false;
  bool _obscurePassword = true;
  bool _submitting = false;
  String? _errorMessage;
  String? _infoMessage;
  bool _showEmbeddedPopupFallback = false;

  PhoneOtpChallenge? _otpChallenge;
  Timer? _resendTimer;
  int _resendSeconds = 0;

  @override
  void initState() {
    super.initState();
    _isRegisterMode = widget.initialRegister;
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _identifierCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    _otpCodeCtrl.dispose();
    _fullNameCtrl.dispose();
    _phoneCtrl.dispose();
    _optionalEmailCtrl.dispose();
    _shopNameCtrl.dispose();
    _shopAddressCtrl.dispose();
    _shopPhotoCtrl.dispose();
    _doc1Ctrl.dispose();
    _doc2Ctrl.dispose();
    super.dispose();
  }

  void _startResendCooldown() {
    _resendTimer?.cancel();
    setState(() => _resendSeconds = 45);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendSeconds <= 1) {
        timer.cancel();
        setState(() => _resendSeconds = 0);
      } else {
        setState(() => _resendSeconds -= 1);
      }
    });
  }

  Future<void> _sendOtp() async {
    final rawPhone =
        _isRegisterMode ? _phoneCtrl.text.trim() : _identifierCtrl.text.trim();
    if (!AppConfig.isValidMobile10(rawPhone)) {
      setState(() {
        _errorMessage = ref.read(appStringsProvider).isHindi
            ? 'OTP के लिए मान्य 10 अंकों का मोबाइल नंबर दर्ज करें'
            : 'Enter a valid 10-digit Indian mobile number to send OTP';
      });
      return;
    }
    setState(() {
      _submitting = true;
      _errorMessage = null;
      _infoMessage = null;
    });
    try {
      final challenge = await ref
          .read(authRepositoryProvider)
          .sendPhoneOtp(phone10: rawPhone);
      if (!mounted) return;
      _startResendCooldown();
      setState(() {
        _otpChallenge = challenge;
        _infoMessage = ref.read(appStringsProvider).isHindi
            ? '+91 ${AppConfig.normalizeMobile10(rawPhone)} पर OTP भेजा गया है।'
            : 'OTP sent to +91 ${AppConfig.normalizeMobile10(rawPhone)}.';
      });
      if (challenge.verificationId == '' &&
          challenge.webConfirmationResult == null) {
        final user =
            ref.read(authRepositoryProvider).currentFirebaseUser;
        if (user != null) {
          final profile = await ref
              .read(authRepositoryProvider)
              .fetchUserProfile(user.uid);
          if (mounted) _navigateForProfile(profile);
        }
      }
    } on AuthActionException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _handleOtpVerifyAndSubmit(List<MarketArea> areas) async {
    if (_otpChallenge == null) {
      await _sendOtp();
      return;
    }
    final code = _otpCodeCtrl.text.trim();
    if (code.length < 6) {
      setState(() {
        _errorMessage = 'Please enter the 6-digit OTP code.';
      });
      return;
    }
    final selectedArea = areas.where((a) => a.areaId == _selectedAreaId).firstOrNull;
    setState(() {
      _submitting = true;
      _errorMessage = null;
    });
    try {
      final profile =
          await ref.read(authRepositoryProvider).completePhoneOtpSignIn(
                challenge: _otpChallenge!,
                smsCode: code,
                displayName: _fullNameCtrl.text.trim(),
                areaId: selectedArea?.areaId ?? _selectedAreaId,
                areaName: selectedArea?.nameEn ?? 'Naurangia',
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
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _handlePasswordSubmit(
    List<MarketArea> areas,
    List<MarketCategory> categories,
  ) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _submitting = true;
      _errorMessage = null;
      _infoMessage = null;
      _showEmbeddedPopupFallback = false;
    });
    try {
      final authRepo = ref.read(authRepositoryProvider);
      final selectedArea =
          areas.where((a) => a.areaId == _selectedAreaId).firstOrNull;
      final areaName = selectedArea?.nameEn ?? 'Naurangia';

      if (!_isRegisterMode) {
        final profile = await authRepo.signInWithEmailAndPassword(
          email: _identifierCtrl.text.trim(),
          password: _passwordCtrl.text,
        );
        if (!mounted) return;
        _navigateForProfile(profile);
        return;
      }

      if (_registerRole == _RegisterRole.customer) {
        final profile = await authRepo.registerCustomerWithEmailAndPassword(
          email: _optionalEmailCtrl.text.trim(),
          password: _passwordCtrl.text,
          displayName: _fullNameCtrl.text.trim(),
          phone: _phoneCtrl.text.trim(),
          areaId: selectedArea?.areaId ?? _selectedAreaId,
          areaName: areaName,
        );
        if (!mounted) return;
        _navigateForProfile(profile);
      } else {
        final selectedCat =
            categories.where((c) => c.categoryId == _selectedCategoryId).firstOrNull;
        final docs = <String>[
          if (_doc1Ctrl.text.trim().isNotEmpty) _doc1Ctrl.text.trim(),
          if (_doc2Ctrl.text.trim().isNotEmpty) _doc2Ctrl.text.trim(),
        ];
        final profile = await authRepo.registerSellerApplication(
          ownerName: _fullNameCtrl.text.trim(),
          phone: _phoneCtrl.text.trim(),
          email: _optionalEmailCtrl.text.trim(),
          password: _passwordCtrl.text,
          shopName: _shopNameCtrl.text.trim(),
          shopAddress: _shopAddressCtrl.text.trim(),
          areaId: selectedArea?.areaId ?? _selectedAreaId,
          areaName: areaName,
          categoryId: selectedCat?.categoryId ?? _selectedCategoryId,
          categoryName: selectedCat?.nameEn ?? 'Grocery',
          shopPhotoUrl: _shopPhotoCtrl.text.trim(),
          verificationDocs: docs,
        );
        if (!mounted) return;
        _navigateForProfile(profile);
      }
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
      _infoMessage = null;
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

  Future<void> _openForgotPasswordDialog(AppStrings strings) async {
    final resetCtrl = TextEditingController(
      text: _identifierCtrl.text.contains('@') ? _identifierCtrl.text.trim() : '',
    );
    String? dialogStatus;
    bool sending = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: Text(
                strings.isHindi ? 'पासवर्ड रीसेट करें' : 'Forgot Password',
              ),
              content: SizedBox(
                width: 380,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      strings.isHindi
                          ? 'अपना पंजीकृत ईमेल दर्ज करें। यदि आपने केवल मोबाइल नंबर से खाता बनाया है, तो रीसेट के लिए मार्केट एडमिन से संपर्क करें।'
                          : 'Enter your registered email address for a reset link. If you registered with mobile number only, please contact the Market Admin for assistance.',
                      style: Theme.of(ctx)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: resetCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: InputDecoration(
                        labelText: strings.isHindi
                            ? 'पंजीकृत ईमेल'
                            : 'Registered Email Address',
                        prefixIcon: const Icon(Icons.email_outlined),
                      ),
                    ),
                    if (dialogStatus != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        dialogStatus!,
                        style: Theme.of(ctx)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: AppColors.primary),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: Text(strings.cancel),
                ),
                FilledButton(
                  onPressed: sending
                      ? null
                      : () async {
                          setDialogState(() {
                            sending = true;
                            dialogStatus = null;
                          });
                          try {
                            await ref
                                .read(authRepositoryProvider)
                                .sendPasswordResetEmail(resetCtrl.text.trim());
                            setDialogState(() {
                              sending = false;
                              dialogStatus = strings.isHindi
                                  ? 'रीसेट लिंक आपके ईमेल पर भेज दिया गया है।'
                                  : 'Password reset link sent to your email.';
                            });
                          } catch (e) {
                            setDialogState(() {
                              sending = false;
                              dialogStatus = e.toString();
                            });
                          }
                        },
                  child: Text(
                    sending
                        ? '...'
                        : (strings.isHindi ? 'लिंक भेजें' : 'Send Reset Link'),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
    resetCtrl.dispose();
  }

  String _resolveCustomerTarget() {
    final next = widget.nextPath?.trim();
    if (next != null &&
        next.startsWith('/') &&
        !next.startsWith('//') &&
        !next.startsWith('/login') &&
        !next.startsWith('/register') &&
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
    if (profile.isPendingSeller || profile.role == UserRole.seller) {
      context.go('/account-status');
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
    final areas = ref.watch(activeAreasProvider).value ??
        AppConfig.defaultAreas
            .asMap()
            .entries
            .map(
              (e) => MarketArea(
                areaId: e.value.id,
                nameEn: e.value.en,
                nameHi: e.value.hi,
                deliveryMinutes: e.value.eta,
                sortOrder: e.key,
              ),
            )
            .toList();
    final categories =
        ref.watch(activeCategoriesProvider).value ?? const <MarketCategory>[];
    final effectiveAreaId =
        areas.any((a) => a.areaId == _selectedAreaId)
            ? _selectedAreaId
            : (areas.isNotEmpty ? areas.first.areaId : 'naurangia');
    final effectiveCategoryId = categories.any((c) => c.categoryId == _selectedCategoryId)
        ? _selectedCategoryId
        : (categories.isNotEmpty ? categories.first.categoryId : 'cat-grocery');

    final embeddedPreview = kIsWeb && isEmbeddedIframe();
    final browserUrl = currentBrowserUrl();

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go('/'),
          tooltip: strings.home,
        ),
        title: Text(strings.accountLogin),
        actions: [
          TextButton(
            onPressed: () => ref.read(localeProvider.notifier).toggle(),
            child: Text(
              strings.isHindi ? 'English' : 'हिन्दी',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
                side: const BorderSide(color: AppColors.border),
              ),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Brand Logo Header
                      Column(
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              gradient: AppColors.purpleGradient,
                              borderRadius: BorderRadius.circular(18),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.primary.withValues(alpha: 0.25),
                                  blurRadius: 16,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: const Stack(
                              alignment: Alignment.center,
                              children: [
                                Icon(
                                  Icons.shopping_bag_rounded,
                                  color: Colors.white,
                                  size: 32,
                                ),
                                Positioned(
                                  right: 10,
                                  bottom: 10,
                                  child: CircleAvatar(
                                    radius: 7,
                                    backgroundColor: AppColors.secondary,
                                    child: Icon(
                                      Icons.check,
                                      size: 10,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            AppConfig.brandName,
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.primary,
                                  letterSpacing: 0.5,
                                ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            strings.isHindi
                                ? 'नौरंगिया बाज़ार में आपका स्वागत है'
                                : 'Welcome to Naurangia Bazaar',
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      if (!_enablePhoneOtp) ...[
                        Text(
                          strings.googleLoginSubtitle,
                          textAlign: TextAlign.center,
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(
                                color: AppColors.textSecondary,
                                height: 1.45,
                              ),
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primarySoft,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.verified_user_outlined,
                                    size: 14,
                                    color: AppColors.primary,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    strings.isHindi
                                        ? 'सुरक्षित Gmail लॉगिन'
                                        : 'Secure Gmail Sign-In',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primaryDark,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.secondarySoft,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.bolt_rounded,
                                    size: 14,
                                    color: AppColors.inStock,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    strings.isHindi
                                        ? 'तुरंत खाता सेटअप'
                                        : 'One-Tap Access',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.inStock,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                      ] else ...[
                        // Sign In / Create Account Toggle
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
                              icon: const Icon(
                                Icons.person_add_outlined,
                                size: 17,
                              ),
                              label: Text(
                                strings.isHindi
                                    ? 'नया पंजीकरण'
                                    : 'Create Account',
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
                                    _infoMessage = null;
                                    _otpChallenge = null;
                                    _formKey.currentState?.reset();
                                  });
                                },
                        ),
                        const SizedBox(height: 16),
                      ],

                      if (_errorMessage != null) ...[
                        _StatusAlertBanner(
                          message: _errorMessage!,
                          isError: true,
                        ),
                        const SizedBox(height: 14),
                      ],
                      if (_infoMessage != null) ...[
                        _StatusAlertBanner(
                          message: _infoMessage!,
                          isError: false,
                        ),
                        const SizedBox(height: 14),
                      ],

                      if (_enablePhoneOtp) ...[
                        if (!_isRegisterMode) ...[
                        // SIGN IN MODE
                        Row(
                          children: [
                            Expanded(
                              child: ChoiceChip(
                                label: Center(
                                  child: Text(
                                    strings.isHindi
                                        ? 'मोबाइल / ईमेल पासवर्ड'
                                        : 'Password Login',
                                  ),
                                ),
                                selected: _signInMethod == _SignInMethod.password,
                                onSelected: _submitting
                                    ? null
                                    : (_) => setState(() {
                                          _signInMethod = _SignInMethod.password;
                                          _errorMessage = null;
                                        }),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ChoiceChip(
                                label: Center(
                                  child: Text(
                                    strings.isHindi ? 'OTP लॉगिन' : 'Mobile OTP',
                                  ),
                                ),
                                selected: _signInMethod == _SignInMethod.otp,
                                onSelected: _submitting
                                    ? null
                                    : (_) => setState(() {
                                          _signInMethod = _SignInMethod.otp;
                                          _errorMessage = null;
                                        }),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _identifierCtrl,
                          keyboardType: _signInMethod == _SignInMethod.otp
                              ? TextInputType.phone
                              : TextInputType.emailAddress,
                          enabled: !_submitting,
                          decoration: InputDecoration(
                            labelText: _signInMethod == _SignInMethod.otp
                                ? (strings.isHindi
                                    ? 'मोबाइल नंबर (10 अंक) *'
                                    : 'Mobile Number (10 digits) *')
                                : (strings.isHindi
                                    ? 'मोबाइल नंबर या ईमेल *'
                                    : 'Mobile Number or Email *'),
                            hintText: _signInMethod == _SignInMethod.otp
                                ? '9876543210'
                                : '9876543210 or name@example.com',
                            prefixIcon: Icon(
                              _signInMethod == _SignInMethod.otp
                                  ? Icons.phone_android_rounded
                                  : Icons.person_outline_rounded,
                            ),
                          ),
                          validator: (v) {
                            final t = v?.trim() ?? '';
                            if (_signInMethod == _SignInMethod.otp) {
                              return AppConfig.isValidMobile10(t)
                                  ? null
                                  : 'Enter a valid 10-digit mobile number';
                            }
                            if (t.isEmpty ||
                                (!t.contains('@') &&
                                    !AppConfig.isValidMobile10(t))) {
                              return strings.isHindi
                                  ? 'मान्य ईमेल या 10 अंकों का मोबाइल नंबर दर्ज करें'
                                  : 'Enter a valid email address';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        if (_signInMethod == _SignInMethod.password) ...[
                          TextFormField(
                            controller: _passwordCtrl,
                            obscureText: _obscurePassword,
                            enabled: !_submitting,
                            onFieldSubmitted: (_) =>
                                _handlePasswordSubmit(areas, categories),
                            decoration: InputDecoration(
                              labelText:
                                  strings.isHindi ? 'पासवर्ड *' : 'Password *',
                              prefixIcon: const Icon(Icons.lock_outline_rounded),
                              suffixIcon: IconButton(
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                              ),
                            ),
                            validator: (v) {
                              if ((v ?? '').isEmpty) {
                                return strings.isHindi
                                    ? 'पासवर्ड आवश्यक है'
                                    : 'Password is required';
                              }
                              return null;
                            },
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: _submitting
                                  ? null
                                  : () => _openForgotPasswordDialog(strings),
                              child: Text(
                                strings.isHindi
                                    ? 'पासवर्ड भूल गए?'
                                    : 'Forgot Password?',
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          FilledButton(
                            onPressed: _submitting
                                ? null
                                : () => _handlePasswordSubmit(areas, categories),
                            child: _submitting
                                ? const _ButtonSpinner()
                                : Text(
                                    strings.isHindi ? 'लॉगिन करें' : 'Sign In',
                                  ),
                          ),
                        ] else ...[
                          if (_otpChallenge != null) ...[
                            TextFormField(
                              controller: _otpCodeCtrl,
                              keyboardType: TextInputType.number,
                              maxLength: 6,
                              enabled: !_submitting,
                              decoration: InputDecoration(
                                labelText: strings.isHindi
                                    ? '6 अंकों का OTP दर्ज करें *'
                                    : 'Enter 6-digit SMS OTP *',
                                prefixIcon: const Icon(Icons.sms_outlined),
                              ),
                            ),
                            const SizedBox(height: 8),
                          ],
                          FilledButton.icon(
                            onPressed: _submitting
                                ? null
                                : () => _handleOtpVerifyAndSubmit(areas),
                            icon: Icon(
                              _otpChallenge == null
                                  ? Icons.send_rounded
                                  : Icons.verified_user_rounded,
                            ),
                            label: _submitting
                                ? const _ButtonSpinner()
                                : Text(
                                    _otpChallenge == null
                                        ? (strings.isHindi
                                            ? 'OTP भेजें'
                                            : 'Send OTP')
                                        : (strings.isHindi
                                            ? 'OTP सत्यापित कर लॉगिन करें'
                                            : 'Verify & Login'),
                                  ),
                          ),
                          if (_otpChallenge != null)
                            TextButton(
                              onPressed: (_submitting || _resendSeconds > 0)
                                  ? null
                                  : _sendOtp,
                              child: Text(
                                _resendSeconds > 0
                                    ? 'Resend OTP in ${_resendSeconds}s'
                                    : 'Resend OTP',
                              ),
                            ),
                        ],
                      ] else ...[
                        // REGISTRATION MODE (Customer or Seller)
                        SegmentedButton<_RegisterRole>(
                          segments: [
                            ButtonSegment<_RegisterRole>(
                              value: _RegisterRole.customer,
                              icon: const Icon(Icons.person_outline_rounded, size: 17),
                              label: Text(
                                strings.isHindi ? 'ग्राहक खाता' : 'Customer',
                              ),
                            ),
                            ButtonSegment<_RegisterRole>(
                              value: _RegisterRole.seller,
                              icon: const Icon(Icons.storefront_outlined, size: 17),
                              label: Text(
                                strings.isHindi ? 'दुकानदार' : 'Seller / Shop',
                              ),
                            ),
                          ],
                          selected: <_RegisterRole>{_registerRole},
                          onSelectionChanged: _submitting
                              ? null
                              : (s) => setState(() {
                                    _registerRole = s.first;
                                    _errorMessage = null;
                                  }),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: _registerRole == _RegisterRole.seller
                                ? AppColors.orangeSoft
                                : AppColors.primarySoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            _registerRole == _RegisterRole.seller
                                ? (strings.isHindi
                                    ? 'दुकानदार पंजीकरण: एडमिन द्वारा दुकान व दस्तावेज़ सत्यापन के बाद ही खाता सक्रिय होगा।'
                                    : 'Seller accounts remain Pending until verified and approved by the Market Admin.')
                                : (strings.isHindi
                                    ? 'मुफ्त ग्राहक खाता बनाएँ, सामान कार्ट में जोड़ें और अपने क्षेत्र में ऑर्डर करें।'
                                    : 'Create a free Customer account to shop across Naurangia, compare prices, and track orders.'),
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: _registerRole == _RegisterRole.seller
                                      ? AppColors.orangeDark
                                      : AppColors.primaryDark,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _fullNameCtrl,
                          textCapitalization: TextCapitalization.words,
                          enabled: !_submitting,
                          decoration: InputDecoration(
                            labelText: _registerRole == _RegisterRole.seller
                                ? (strings.isHindi
                                    ? 'दुकान मालिक का नाम *'
                                    : 'Owner Name *')
                                : (strings.isHindi
                                    ? 'पूरा नाम *'
                                    : 'Full Name *'),
                            prefixIcon: const Icon(Icons.badge_outlined),
                          ),
                          validator: (v) {
                            final trimmed = v?.trim() ?? '';
                            if (trimmed.isEmpty) return 'Name is required';
                            if (_registerRole == _RegisterRole.seller &&
                                trimmed.length < 2) {
                              return 'Enter at least 2 characters';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _phoneCtrl,
                          keyboardType: TextInputType.phone,
                          enabled: !_submitting,
                          decoration: InputDecoration(
                            labelText: strings.isHindi
                                ? 'मोबाइल नंबर (10 अंक) *'
                                : 'Mobile Number (10 digits) *',
                            hintText: '9876543210',
                            prefixIcon: const Icon(Icons.phone_outlined),
                          ),
                          validator: (v) =>
                              AppConfig.isValidMobile10(v ?? '')
                                  ? null
                                  : 'Enter a valid 10-digit mobile number',
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _optionalEmailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          enabled: !_submitting,
                          decoration: InputDecoration(
                            labelText: strings.isHindi
                                ? 'ईमेल (वैकल्पिक — पासवर्ड रीसेट हेतु)'
                                : 'Email (Optional — for password reset)',
                            prefixIcon: const Icon(Icons.email_outlined),
                          ),
                          validator: (v) {
                            final t = v?.trim() ?? '';
                            if (t.isNotEmpty && !t.contains('@')) {
                              return 'Enter a valid email or leave blank';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          initialValue: effectiveAreaId,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: _registerRole == _RegisterRole.seller
                                ? (strings.isHindi
                                    ? 'दुकान का क्षेत्र *'
                                    : 'Shop Area *')
                                : (strings.isHindi
                                    ? 'डिलीवरी क्षेत्र *'
                                    : 'Delivery Area *'),
                            prefixIcon: const Icon(Icons.location_on_outlined),
                          ),
                          items: areas
                              .map(
                                (a) => DropdownMenuItem(
                                  value: a.areaId,
                                  child: Text(a.localizedName(strings.languageCode)),
                                ),
                              )
                              .toList(),
                          onChanged: _submitting
                              ? null
                              : (v) {
                                  if (v != null) {
                                    setState(() => _selectedAreaId = v);
                                  }
                                },
                        ),
                        if (_registerRole == _RegisterRole.seller) ...[
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _shopNameCtrl,
                            textCapitalization: TextCapitalization.words,
                            enabled: !_submitting,
                            decoration: InputDecoration(
                              labelText: strings.isHindi
                                  ? 'दुकान का नाम *'
                                  : 'Shop Name *',
                              prefixIcon: const Icon(Icons.storefront_rounded),
                            ),
                            validator: (v) => (v?.trim().length ?? 0) < 2
                                ? 'Enter your shop name'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _shopAddressCtrl,
                            enabled: !_submitting,
                            decoration: InputDecoration(
                              labelText: strings.isHindi
                                  ? 'दुकान का पता / चौराहा *'
                                  : 'Shop Address *',
                              prefixIcon: const Icon(Icons.pin_drop_outlined),
                            ),
                            validator: (v) => (v?.trim().length ?? 0) < 3
                                ? 'Enter shop address'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          if (categories.isNotEmpty)
                            DropdownButtonFormField<String>(
                              initialValue: effectiveCategoryId,
                              isExpanded: true,
                              decoration: InputDecoration(
                                labelText: strings.isHindi
                                    ? 'दुकान की मुख्य श्रेणी *'
                                    : 'Shop Category *',
                                prefixIcon: const Icon(Icons.category_outlined),
                              ),
                              items: categories
                                  .map(
                                    (c) => DropdownMenuItem(
                                      value: c.categoryId,
                                      child: Text(
                                        c.localizedName(strings.languageCode),
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: _submitting
                                  ? null
                                  : (v) {
                                      if (v != null) {
                                        setState(() => _selectedCategoryId = v);
                                      }
                                    },
                            ),
                          const SizedBox(height: 14),
                          BazaarImagePickerField(
                            slot: BazaarImageSlot.shopLogo,
                            controller: _shopPhotoCtrl,
                            strings: strings,
                            enabled: !_submitting,
                            onChanged: () => setState(() {}),
                          ),
                          const SizedBox(height: 12),
                          BazaarImagePickerField(
                            slot: BazaarImageSlot.verificationDoc,
                            controller: _doc1Ctrl,
                            strings: strings,
                            enabled: !_submitting,
                            onChanged: () => setState(() {}),
                          ),
                          if (!_showSecondDoc)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton.icon(
                                onPressed: () =>
                                    setState(() => _showSecondDoc = true),
                                icon: const Icon(Icons.add_a_photo_outlined, size: 17),
                                label: Text(
                                  strings.isHindi
                                      ? 'दूसरा सत्यापन दस्तावेज़ जोड़ें'
                                      : 'Add 2nd Verification Document (Optional)',
                                ),
                              ),
                            )
                          else ...[
                            const SizedBox(height: 10),
                            BazaarImagePickerField(
                              slot: BazaarImageSlot.verificationDoc,
                              controller: _doc2Ctrl,
                              strings: strings,
                              enabled: !_submitting,
                              onChanged: () => setState(() {}),
                            ),
                          ],
                        ],
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _passwordCtrl,
                          obscureText: _obscurePassword,
                          enabled: !_submitting,
                          decoration: InputDecoration(
                            labelText: strings.isHindi
                                ? 'पासवर्ड बनाएँ *'
                                : 'Create Password *',
                            prefixIcon: const Icon(Icons.lock_outline_rounded),
                            suffixIcon: IconButton(
                              onPressed: () => setState(
                                () => _obscurePassword = !_obscurePassword,
                              ),
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                            ),
                          ),
                          validator: (v) {
                            if ((v ?? '').length < 6) {
                              return strings.isHindi
                                  ? 'कम से कम 6 अक्षर का पासवर्ड चुनें'
                                  : 'Password must be at least 6 characters';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _confirmPasswordCtrl,
                          obscureText: _obscurePassword,
                          enabled: !_submitting,
                          decoration: InputDecoration(
                            labelText: strings.isHindi
                                ? 'पासवर्ड की पुष्टि करें *'
                                : 'Confirm Password *',
                            prefixIcon: const Icon(Icons.lock_reset_rounded),
                          ),
                          validator: (v) {
                            if (v != _passwordCtrl.text) {
                              return strings.isHindi
                                  ? 'पासवर्ड मेल नहीं खा रहे हैं'
                                  : 'Passwords do not match';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 18),
                        FilledButton(
                          onPressed: _submitting
                              ? null
                              : () => _handlePasswordSubmit(areas, categories),
                          child: _submitting
                              ? const _ButtonSpinner()
                              : Text(
                                  _registerRole == _RegisterRole.seller
                                      ? (strings.isHindi
                                          ? 'दुकान पंजीकरण सबमिट करें'
                                          : 'Submit Seller Registration')
                                      : (strings.isHindi
                                          ? 'ग्राहक खाता बनाएँ'
                                          : 'Create Customer Account'),
                                ),
                        ),
                      ],
                      ],
                      if (_enablePhoneOtp) ...[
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
                                    ?.copyWith(color: AppColors.textSecondary),
                              ),
                            ),
                            const Expanded(child: Divider()),
                          ],
                        ),
                        const SizedBox(height: 14),
                        OutlinedButton.icon(
                          onPressed: _submitting ? null : _handleGoogleSignIn,
                          icon: const Icon(Icons.g_mobiledata_rounded, size: 24),
                          label: Text(
                            strings.isHindi
                                ? 'Google से जारी रखें'
                                : 'Sign in with Google',
                          ),
                        ),
                      ] else ...[
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.06),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.verified_user_outlined,
                                size: 20,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  strings.googleLoginSubtitle,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                        color: AppColors.textSecondary,
                                        height: 1.35,
                                      ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: FilledButton.icon(
                            onPressed: _submitting ? null : _handleGoogleSignIn,
                            icon: _submitting
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Container(
                                    width: 24,
                                    height: 24,
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    alignment: Alignment.center,
                                    child: const Text(
                                      'G',
                                      style: TextStyle(
                                        color: AppColors.primary,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                        height: 1,
                                      ),
                                    ),
                                  ),
                            label: Text(
                              strings.continueWithGoogle,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                      ],
                      if ((embeddedPreview || _showEmbeddedPopupFallback) &&
                          browserUrl.isNotEmpty) ...[
                        const SizedBox(height: 10),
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
                      const SizedBox(height: 10),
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

class _ButtonSpinner extends StatelessWidget {
  const _ButtonSpinner();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 20,
      height: 20,
      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
    );
  }
}

class _StatusAlertBanner extends StatelessWidget {
  const _StatusAlertBanner({
    required this.message,
    required this.isError,
  });

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final color = isError ? AppColors.red : AppColors.secondaryDark;
    final bg = isError ? AppColors.redSoft : AppColors.secondarySoft;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isError ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded,
            color: color,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}
