import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/l10n/app_strings.dart';
import '../core/l10n/locale_controller.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';

class SuitFlowApp extends ConsumerWidget {
  const SuitFlowApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final locale = ref.watch(localeProvider);

    return MaterialApp.router(
      onGenerateTitle: (context) => AppStrings.of(context).appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      locale: locale,
      supportedLocales: AppStrings.supportedLocales,
      localizationsDelegates: const [
        AppStrings.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        final isUrdu = Localizations.localeOf(context).languageCode == 'ur';
        if (!isUrdu || child == null) return child ?? const SizedBox.shrink();
        return Theme(data: AppTheme.forUrdu(Theme.of(context)), child: child);
      },
      routerConfig: router,
    );
  }
}
