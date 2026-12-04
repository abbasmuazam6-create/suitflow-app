import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Remembers the language the person picked ("en" or "ur"). A storage problem
/// never stops the app: it just falls back to the phone's language.
class LanguageStorage {
  LanguageStorage([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'language';

  final FlutterSecureStorage _storage;

  Future<String?> read() async {
    try {
      return await _storage.read(key: _key);
    } catch (_) {
      return null;
    }
  }

  Future<void> save(String code) async {
    try {
      await _storage.write(key: _key, value: code);
    } catch (_) {}
  }
}

final languageStorageProvider = Provider<LanguageStorage>(
  (ref) => LanguageStorage(),
);
