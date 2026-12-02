import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:suitflow_app/core/network/api_exception.dart';
import 'package:suitflow_app/core/storage/token_storage.dart';
import 'package:suitflow_app/features/auth/data/auth_repository.dart';
import 'package:suitflow_app/features/auth/domain/auth_user.dart';

class FakeTokenStorage extends TokenStorage {
  FakeTokenStorage([this.token]);

  String? token;

  @override
  Future<String?> read() async => token;

  @override
  Future<void> save(String value) async => token = value;

  @override
  Future<void> clear() async => token = null;
}

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({this.user, this.loginError, this.meError});

  AuthUser? user;
  ApiException? loginError;
  ApiException? meError;
  int logouts = 0;

  @override
  Future<AuthSession> login({
    required String login,
    required String password,
  }) async {
    if (loginError != null) throw loginError!;
    return AuthSession(token: 'new-token', user: user!);
  }

  @override
  Future<AuthUser> currentUser() async {
    if (meError != null) throw meError!;
    return user!;
  }

  @override
  Future<void> logout() async => logouts++;
}

const warehouseUser = AuthUser(
  id: 2,
  name: 'Bilal',
  email: 'bilal@example.com',
  businessName: 'Alpha Suits',
  roles: ['Warehouse'],
  permissions: ['inventory.view', 'inventory.manage', 'suppliers.view'],
);

const platformAdmin = AuthUser(
  id: 1,
  name: 'Root',
  email: 'root@example.com',
  isSuperAdmin: true,
);

/// Provider overrides for a test app with no network or secure storage.
List<Override> fakeOverrides(
  FakeAuthRepository repository,
  FakeTokenStorage tokens,
) {
  return [
    authRepositoryProvider.overrideWithValue(repository),
    tokenStorageProvider.overrideWithValue(tokens),
  ];
}
