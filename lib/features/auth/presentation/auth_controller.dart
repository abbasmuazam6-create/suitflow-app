import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/resource_repository.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/storage/offline_store.dart';
import '../../../core/storage/token_storage.dart';
import '../data/auth_repository.dart';
import '../domain/auth_user.dart';

/// A platform administrator tried to sign in to the app. They use the web
/// dashboard instead.
class PlatformAdminException implements Exception {
  const PlatformAdminException();
}

/// Who is signed in. `null` means signed out.
class AuthController extends AsyncNotifier<AuthUser?> {
  @override
  Future<AuthUser?> build() async {
    final tokens = ref.read(tokenStorageProvider);
    if (await tokens.read() == null) return null;

    try {
      return await _remember(
        await ref.read(authRepositoryProvider).currentUser(),
      );
    } on ApiException catch (error) {
      // No signal: open with the person as they were last seen, so a
      // representative can still record work in a village.
      if (error.statusCode == null) {
        final saved = await _lastUser();
        if (saved != null) return saved;
      }
      // An expired or revoked token means signed out. Anything else (no
      // signal, server down) is shown with a retry, and the token is kept.
      if (error.statusCode == 401 || error.statusCode == 403) {
        await tokens.clear();
        return null;
      }
      rethrow;
    }
  }

  /// Throws [ApiException] for wrong credentials or no connection, and
  /// [PlatformAdminException] for a super admin account.
  Future<void> login(String login, String password) async {
    final repository = ref.read(authRepositoryProvider);
    final tokens = ref.read(tokenStorageProvider);

    final session = await repository.login(login: login, password: password);
    await tokens.save(session.token);

    if (session.user.isSuperAdmin) {
      try {
        await repository.logout();
      } on ApiException {
        // The token is dropped locally either way.
      }
      await tokens.clear();
      throw const PlatformAdminException();
    }

    ref.read(resourceRepositoryProvider).clearCache();
    state = AsyncData(await _remember(session.user));
  }

  static const _lastUserKey = 'last_user';

  /// Notes who is signed in (so saved lists and the queue are theirs) and keeps
  /// their details for opening the app without signal.
  Future<AuthUser> _remember(AuthUser user) async {
    final store = ref.read(offlineStoreProvider);
    store.owner = user.id;
    if (user.source != null) {
      await store.write(_lastUserKey, jsonEncode(user.source));
    }
    return user;
  }

  Future<AuthUser?> _lastUser() async {
    final store = ref.read(offlineStoreProvider);
    final raw = await store.read(_lastUserKey);
    if (raw == null) return null;
    try {
      final user = AuthUser.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      store.owner = user.id;
      return user;
    } catch (_) {
      return null;
    }
  }

  /// Asks the server for the signed-in person again, so a changed business
  /// profile or logo shows everywhere.
  Future<void> reloadUser() async {
    final user = await ref.read(authRepositoryProvider).currentUser();
    state = AsyncData(await _remember(user));
  }

  Future<void> logout() async {
    try {
      await ref.read(authRepositoryProvider).logout();
    } on ApiException {
      // Signing out works offline: the token is removed from this phone.
    }
    await ref.read(tokenStorageProvider).clear();
    await ref.read(offlineStoreProvider).remove('last_user');
    ref.read(offlineStoreProvider).owner = null;
    ref.read(resourceRepositoryProvider).clearCache();
    state = const AsyncData(null);
  }
}

/// No automatic retry: when the session cannot be checked the splash screen
/// shows the error and the person taps "Try again".
final authControllerProvider = AsyncNotifierProvider<AuthController, AuthUser?>(
  AuthController.new,
  retry: (retryCount, error) => null,
);
