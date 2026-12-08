import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/language_button.dart';
import 'auth_controller.dart';

/// Sign in. A dark gradient top carries the logo, which settles in first, then
/// the name, then the form card rises from below. A wrong password shakes the
/// card once. Nothing loops, and reduced-motion settings skip it all.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with TickerProviderStateMixin {
  static const _logoAsset = 'assets/icon/suitflow_icon.png';

  final _formKey = GlobalKey<FormState>();
  final _login = TextEditingController();
  final _password = TextEditingController();
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  bool _busy = false;
  bool _hidden = true;
  bool _started = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _intro.value = 1;
    } else {
      _intro.forward();
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    _shake.dispose();
    _login.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (_busy) return;
    if (!_formKey.currentState!.validate()) {
      _shakeCard();
      return;
    }

    final strings = AppStrings.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await ref
          .read(authControllerProvider.notifier)
          .login(_login.text.trim(), _password.text);
      // The router moves to the home screen once the user is signed in.
    } on PlatformAdminException {
      _fail(strings.platformAdminUsesWeb);
    } on ApiException catch (error) {
      _fail(error.message);
    } catch (_) {
      _fail(strings.genericError);
    }
  }

  void _shakeCard() {
    if (!MediaQuery.disableAnimationsOf(context)) _shake.forward(from: 0);
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = message;
    });
    _shakeCard();
  }

  /// Fades and moves a part of the page in during its slice of the intro.
  Widget _reveal({
    required double begin,
    required double end,
    required Widget child,
    double rise = AppSpacing.md,
  }) {
    final curve = CurvedAnimation(
      parent: _intro,
      curve: Interval(begin, end, curve: Curves.easeOutCubic),
    );
    return AnimatedBuilder(
      animation: curve,
      child: child,
      builder: (context, child) => Opacity(
        opacity: curve.value,
        child: Transform.translate(
          offset: Offset(0, (1 - curve.value) * rise),
          child: child,
        ),
      ),
    );
  }

  Widget _logo() {
    final curve = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0, 0.5, curve: Curves.easeOutBack),
    );
    return AnimatedBuilder(
      animation: curve,
      builder: (context, child) => Opacity(
        opacity: curve.value.clamp(0.0, 1.0),
        child: Transform.scale(
          scale: 0.5 + 0.5 * curve.value,
          child: Transform.rotate(angle: (1 - curve.value) * -0.35, child: child),
        ),
      ),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.xs),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: AppColors.warmGradient,
          boxShadow: [
            BoxShadow(
              color: AppColors.amber.withValues(alpha: 0.35),
              blurRadius: AppSpacing.xl,
            ),
          ],
        ),
        child: ClipOval(
          child: SizedBox(
            width: AppSizes.loginLogo,
            height: AppSizes.loginLogo,
            child: Transform.scale(
              scale: 1.3,
              child: Image.asset(
                _logoAsset,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const ColoredBox(
                  color: AppColors.midnight,
                  child: Icon(Icons.checkroom, color: AppColors.amber),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _decor(double size, Color color) => DecoratedBox(
        decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        child: SizedBox(width: size, height: size),
      );

  /// The dark gradient band with the logo and the app name. The name sits
  /// inside it, so it is always drawn on the dark colour, whatever the screen
  /// height, status bar or text size.
  Widget _header(AppStrings strings, ThemeData theme) {
    const corners = BorderRadiusDirectional.vertical(
      bottom: Radius.circular(AppRadii.xl),
    );

    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: AppColors.headerGradient,
        borderRadius: corners,
      ),
      child: ClipRRect(
        borderRadius: corners,
        child: Stack(
          children: [
            PositionedDirectional(
              top: -AppSizes.loginDecorLarge / 3,
              end: -AppSizes.loginDecorLarge / 3,
              child: _decor(
                AppSizes.loginDecorLarge,
                AppColors.amber.withValues(alpha: 0.10),
              ),
            ),
            PositionedDirectional(
              bottom: AppSpacing.xl,
              start: -AppSizes.loginDecorSmall / 3,
              child: _decor(
                AppSizes.loginDecorSmall,
                AppColors.rose.withValues(alpha: 0.14),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Center(
                child: ConstrainedBox(
                  constraints:
                      const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.sm,
                      AppSpacing.md,
                      AppSpacing.xl + AppSpacing.lg,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: Theme(
                            data: AppTheme.onHeader(theme),
                            child: const LanguageButton(),
                          ),
                        ),
                        Center(child: _logo()),
                        const SizedBox(height: AppSpacing.md),
                        _reveal(
                          begin: 0.3,
                          end: 0.7,
                          child: Column(
                            children: [
                              Text(
                                strings.appName,
                                key: const Key('login-app-name'),
                                textAlign: TextAlign.center,
                                style: theme.textTheme.headlineMedium?.copyWith(
                                  color: AppColors.onHeader,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                strings.tagline,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: AppColors.onHeaderMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(strings, theme),
            Center(
              child: ConstrainedBox(
                constraints:
                    const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    0,
                    AppSpacing.md,
                    AppSpacing.lg,
                  ),
                  // The card overlaps the bottom edge of the band.
                  child: Transform.translate(
                    offset: const Offset(0, -AppSpacing.lg),
                    child: _reveal(
                      begin: 0.5,
                      end: 1,
                      rise: AppSizes.loginRise,
                      child: AnimatedBuilder(
                        animation: _shake,
                        builder: (context, child) => Transform.translate(
                          offset: Offset(
                            math.sin(_shake.value * math.pi * 5) *
                                (1 - _shake.value) *
                                AppSizes.shakeReach,
                            0,
                          ),
                          child: child,
                        ),
                        child: _form(strings, theme),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _form(AppStrings strings, ThemeData theme) {
    return AppCard(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(strings.welcomeBack, style: theme.textTheme.titleLarge),
              const SizedBox(height: AppSpacing.xs),
              Text(strings.signInHint, style: theme.textTheme.bodyMedium),
              const SizedBox(height: AppSpacing.lg),
              AppTextField(
                controller: _login,
                label: strings.loginLabel,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.username],
                textInputAction: TextInputAction.next,
                enabled: !_busy,
                prefix: const Icon(Icons.person_outline),
                validator: (value) => (value == null || value.trim().isEmpty)
                    ? strings.loginRequired
                    : null,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                controller: _password,
                label: strings.passwordLabel,
                obscureText: _hidden,
                autofillHints: const [AutofillHints.password],
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _signIn(),
                enabled: !_busy,
                prefix: const Icon(Icons.lock_outline),
                suffix: IconButton(
                  key: const Key('password-toggle'),
                  tooltip:
                      _hidden ? strings.showPassword : strings.hidePassword,
                  icon: Icon(
                    _hidden
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: () => setState(() => _hidden = !_hidden),
                ),
                validator: (value) => (value == null || value.isEmpty)
                    ? strings.passwordRequired
                    : null,
              ),
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  _error!,
                  key: const Key('login-error'),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: strings.signIn,
                busy: _busy,
                onPressed: _signIn,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
