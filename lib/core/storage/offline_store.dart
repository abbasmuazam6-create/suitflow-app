import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Small text values kept on the phone for working without signal: the upload
/// queue, saved lists and the last signed-in user. Keys are kept apart per
/// person through [owner], so one phone can serve two people.
abstract class OfflineStore {
  /// Set by the sign-in code; null while nobody is signed in.
  int? owner;

  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> remove(String key);

  String scoped(String key) => 'u${owner ?? 0}:$key';
}

/// Keeps values in the phone's preferences. A problem reading or writing is
/// never an error for the person: the app just works as if nothing was saved.
class SharedPrefsOfflineStore extends OfflineStore {
  @override
  Future<String?> read(String key) async {
    try {
      return (await SharedPreferences.getInstance()).getString(key);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(String key, String value) async {
    try {
      await (await SharedPreferences.getInstance()).setString(key, value);
    } catch (_) {
      // Nothing saved.
    }
  }

  @override
  Future<void> remove(String key) async {
    try {
      await (await SharedPreferences.getInstance()).remove(key);
    } catch (_) {
      // Nothing to remove.
    }
  }
}

final offlineStoreProvider = Provider<OfflineStore>(
  (ref) => SharedPrefsOfflineStore(),
);
