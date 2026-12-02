import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_strings.dart';
import '../l10n/locale_controller.dart';

/// Switches between English and Urdu.
class LanguageButton extends ConsumerWidget {
  const LanguageButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppStrings.of(context);
    final isUrdu = Localizations.localeOf(context).languageCode == 'ur';

    return TextButton(
      onPressed: () => ref
          .read(localeProvider.notifier)
          .set(Locale(isUrdu ? 'en' : 'ur')),
      child: Text(strings.switchLanguage),
    );
  }
}
