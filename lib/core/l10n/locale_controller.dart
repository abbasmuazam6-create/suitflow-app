import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../storage/language_storage.dart';

/// The language the person picked. `null` follows the phone's language until a
/// choice is made; the choice is remembered between launches.
class LocaleController extends Notifier<Locale?> {
  @override
  Locale? build() {
    _restore();
    return null;
  }

  Future<void> _restore() async {
    final code = await ref.read(languageStorageProvider).read();
    if (code == 'en' || code == 'ur') state ??= Locale(code!);
  }

  void set(Locale? locale) {
    state = locale;
    if (locale != null) {
      ref.read(languageStorageProvider).save(locale.languageCode);
    }
  }
}

final localeProvider =
    NotifierProvider<LocaleController, Locale?>(LocaleController.new);
