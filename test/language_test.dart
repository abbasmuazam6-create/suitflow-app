import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suitflow_app/app/theme/app_theme.dart';
import 'package:suitflow_app/core/l10n/locale_controller.dart';
import 'package:suitflow_app/core/storage/language_storage.dart';

import 'support/fakes.dart';

void main() {
  test('a saved language is restored on launch', () async {
    final container = ProviderContainer(
      overrides: [
        languageStorageProvider.overrideWithValue(FakeLanguageStorage('ur')),
      ],
    );
    addTearDown(container.dispose);

    expect(container.read(localeProvider), isNull);
    await Future<void>.delayed(Duration.zero);

    expect(container.read(localeProvider), const Locale('ur'));
  });

  test('picking a language saves it', () {
    final storage = FakeLanguageStorage();
    final container = ProviderContainer(
      overrides: [languageStorageProvider.overrideWithValue(storage)],
    );
    addTearDown(container.dispose);

    container.read(localeProvider.notifier).set(const Locale('ur'));

    expect(container.read(localeProvider), const Locale('ur'));
    expect(storage.code, 'ur');
  });

  test('an unknown saved value is ignored', () async {
    final container = ProviderContainer(
      overrides: [
        languageStorageProvider.overrideWithValue(FakeLanguageStorage('fr')),
      ],
    );
    addTearDown(container.dispose);

    container.read(localeProvider);
    await Future<void>.delayed(Duration.zero);

    expect(container.read(localeProvider), isNull);
  });

  test('the Urdu theme uses the Nastaliq font', () {
    final theme = AppTheme.forUrdu(AppTheme.light());

    expect(theme.textTheme.bodyMedium?.fontFamily, AppTheme.urduFont);
  });
}
