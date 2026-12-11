import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/pdf/pdf_brand.dart';
import '../../../core/pdf/pdf_output.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../modules/domain/module_strings.dart';
import '../data/business_repository.dart';
import '../data/pdf_brand_loader.dart';
import '../domain/business_profile.dart';
import 'business_logo.dart';

/// The business's name, contact details and logo. They appear on the header of
/// every page and on receipts, reports and letterheads. Only people who may
/// manage settings can change them.
class BusinessProfileScreen extends ConsumerStatefulWidget {
  const BusinessProfileScreen({super.key});

  @override
  ConsumerState<BusinessProfileScreen> createState() =>
      _BusinessProfileScreenState();
}

class _BusinessProfileScreenState extends ConsumerState<BusinessProfileScreen> {
  static const _fields = [
    'name',
    'phone',
    'email',
    'address',
    'city',
    'tax_number',
    'footer_note',
  ];

  final _formKey = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _controllers;
  bool _saving = false;
  bool _logoBusy = false;

  @override
  void initState() {
    super.initState();
    final profile = ref.read(authControllerProvider).value?.profile;
    final values = _valuesOf(profile);
    _controllers = {
      for (final key in _fields)
        key: TextEditingController(text: values[key] ?? ''),
    };
  }

  Map<String, String?> _valuesOf(BusinessProfile? profile) => {
        'name': profile?.name,
        'phone': profile?.phone,
        'email': profile?.email,
        'address': profile?.address,
        'city': profile?.city,
        'tax_number': profile?.taxNumber,
        'footer_note': profile?.footerNote,
      };

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _say(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  String _problem(ApiException error) => error.errors.isNotEmpty
      ? error.errors.values.first.join('\n')
      : error.message;

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final strings = AppStrings.of(context);
    setState(() => _saving = true);
    try {
      await ref.read(businessRepositoryProvider).update({
        for (final key in _fields) key: _controllers[key]!.text.trim(),
      });
      await ref.read(authControllerProvider.notifier).reloadUser();
      if (mounted) _say(strings.word('saved'));
    } on ApiException catch (error) {
      if (mounted) _say(_problem(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _changeLogo() async {
    final strings = AppStrings.of(context);
    final picked = await ref.read(logoPickerProvider).pick();
    if (picked == null || !mounted) return;
    setState(() => _logoBusy = true);
    try {
      await ref
          .read(businessRepositoryProvider)
          .uploadLogo(picked.bytes, picked.name);
      ref.invalidate(businessLogoProvider);
      await ref.read(authControllerProvider.notifier).reloadUser();
      if (mounted) _say(strings.word('logo_saved'));
    } on ApiException catch (error) {
      if (mounted) _say(_problem(error));
    } finally {
      if (mounted) setState(() => _logoBusy = false);
    }
  }

  Future<void> _removeLogo() async {
    setState(() => _logoBusy = true);
    try {
      await ref.read(businessRepositoryProvider).removeLogo();
      ref.invalidate(businessLogoProvider);
      await ref.read(authControllerProvider.notifier).reloadUser();
    } on ApiException catch (error) {
      if (mounted) _say(_problem(error));
    } finally {
      if (mounted) setState(() => _logoBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final theme = Theme.of(context);
    final user = ref.watch(authControllerProvider).value;
    final canEdit = user?.can('settings.manage') ?? false;
    final hasLogo = user?.profile?.hasLogo ?? false;

    return Scaffold(
      appBar: BrandedAppBar(title: strings.word('business_profile')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  children: [
                    _logoCard(strings, theme, canEdit, hasLogo),
                    const SizedBox(height: AppSpacing.md),
                    AppCard(
                      child: Column(
                        children: [
                          for (final key in _fields) ...[
                            AppTextField(
                              key: Key('profile-$key'),
                              controller: _controllers[key]!,
                              label: strings.field(key),
                              enabled: canEdit,
                              keyboardType: switch (key) {
                                'phone' => TextInputType.phone,
                                'email' => TextInputType.emailAddress,
                                _ => TextInputType.text,
                              },
                              validator: key == 'name'
                                  ? (value) =>
                                      value == null || value.trim().isEmpty
                                          ? strings.word('required')
                                          : null
                                  : null,
                            ),
                            const SizedBox(height: AppSpacing.md),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppButton(
                      key: const Key('print-letterhead'),
                      label: strings.word('print_letterhead'),
                      quiet: true,
                      onPressed: _printLetterhead,
                    ),
                  ],
                ),
              ),
            ),
            if (canEdit)
              Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: AppButton(
                  key: const Key('profile-save'),
                  label: strings.word('save'),
                  large: true,
                  busy: _saving,
                  onPressed: _save,
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// A blank A4 page with the business's header, a faint logo watermark and
  /// the footer note, to print on.
  Future<void> _printLetterhead() async {
    final brand = await loadPdfBrand(ref);
    if (brand == null) return;
    final bytes = await buildLetterheadPdf(brand);
    await ref.read(pdfOutputProvider).show(bytes, 'letterhead.pdf');
  }

  Widget _logoCard(
    AppStrings strings,
    ThemeData theme,
    bool canEdit,
    bool hasLogo,
  ) {
    return AppCard(
      child: Row(
        children: [
          const BusinessLogo(size: AppSizes.profileLogo),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(strings.word('logo'), style: theme.textTheme.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                Text(strings.word('logo_hint'), style: theme.textTheme.bodySmall),
                if (canEdit) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    children: [
                      AppButton(
                        key: const Key('logo-change'),
                        label: strings.word(hasLogo ? 'change_logo' : 'add_logo'),
                        busy: _logoBusy,
                        onPressed: _changeLogo,
                      ),
                      if (hasLogo)
                        AppButton(
                          key: const Key('logo-remove'),
                          label: strings.word('remove_logo'),
                          quiet: true,
                          onPressed: _logoBusy ? null : _removeLogo,
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
