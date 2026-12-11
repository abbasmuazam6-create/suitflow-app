import 'dart:typed_data';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:suitflow_app/core/data/resource_repository.dart';
import 'package:suitflow_app/core/network/api_exception.dart';
import 'package:suitflow_app/core/pdf/pdf_output.dart';
import 'package:suitflow_app/core/storage/language_storage.dart';
import 'package:suitflow_app/core/storage/offline_store.dart';
import 'package:suitflow_app/core/storage/token_storage.dart';
import 'package:suitflow_app/features/auth/data/auth_repository.dart';
import 'package:suitflow_app/features/auth/domain/auth_user.dart';
import 'package:suitflow_app/features/business/data/business_repository.dart';
import 'package:suitflow_app/features/business/domain/business_profile.dart';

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

class FakeLanguageStorage extends LanguageStorage {
  FakeLanguageStorage([this.code]);

  String? code;

  @override
  Future<String?> read() async => code;

  @override
  Future<void> save(String value) async => code = value;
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
  FakeTokenStorage tokens, [
  ResourceRepository? resources,
  FakePdfOutput? pdf,
]) {
  return [
    authRepositoryProvider.overrideWithValue(repository),
    tokenStorageProvider.overrideWithValue(tokens),
    languageStorageProvider.overrideWithValue(FakeLanguageStorage()),
    pdfOutputProvider.overrideWithValue(pdf ?? FakePdfOutput()),
    offlineStoreProvider.overrideWithValue(MemoryOfflineStore()),
    resourceRepositoryProvider.overrideWithValue(
      resources ?? FakeResourceRepository(),
    ),
  ];
}

class FakeBusinessRepository implements BusinessRepository {
  FakeBusinessRepository({this.logoBytes});

  Uint8List? logoBytes;
  final List<Map<String, dynamic>> updates = [];
  final List<String> uploads = [];
  int removals = 0;

  @override
  Future<BusinessProfile> update(Map<String, dynamic> body) async {
    updates.add(body);
    return BusinessProfile.fromJson({...body, 'has_logo': logoBytes != null});
  }

  @override
  Future<Uint8List?> logo() async => logoBytes;

  @override
  Future<BusinessProfile> uploadLogo(Uint8List bytes, String filename) async {
    uploads.add(filename);
    logoBytes = bytes;
    return const BusinessProfile(name: 'x', hasLogo: true);
  }

  @override
  Future<BusinessProfile> removeLogo() async {
    removals++;
    logoBytes = null;
    return const BusinessProfile(name: 'x');
  }
}

class FakeLogoPicker implements LogoPicker {
  FakeLogoPicker([this.next]);

  PickedLogo? next;

  @override
  Future<PickedLogo?> pick() async => next;
}

/// A resource repository with canned lists and a record of what was sent.
class FakeResourceRepository implements ResourceRepository {
  FakeResourceRepository({
    this.lists = const {},
    this.records = const {},
    this.error,
    this.onSend,
    this.counts = const {},
  });

  /// Called after a successful [send], so a test can add the new record.
  final void Function(String method, String path, Map<String, dynamic> body)?
      onSend;

  int getCalls = 0;

  /// The query of every GET, in order.
  final List<Map<String, dynamic>> getQueries = [];

  /// How many times a list was loaded.
  int listCalls = 0;

  /// What the API answers when only a count is asked, per path.
  final Map<String, int> counts;

  /// The query of every count-only request (filter badges), in order.
  final List<Map<String, dynamic>> countQueries = [];

  /// The query of every list call, in order.
  final List<Map<String, dynamic>> listQueries = [];

  /// Rows returned for a list path.
  final Map<String, List<Map<String, dynamic>>> lists;

  /// Data returned for a single GET path.
  final Map<String, Map<String, dynamic>> records;

  /// Thrown by [send] when set.
  ApiException? error;

  final List<({String method, String path, Map<String, dynamic> body})> sent =
      [];

  /// How many times a refresh asked to forget remembered data.
  int clearCalls = 0;

  @override
  void clearCache() => clearCalls++;

  @override
  Future<PagedResult> list(
    String path, {
    Map<String, dynamic> query = const {},
    int page = 1,
  }) async {
    // A one-row request only asks how many records match (filter badges).
    if (query['per_page'] == 1) {
      countQueries.add(query);
      final all = lists[path] ?? const [];
      return PagedResult(
        items: all.take(1).toList(),
        currentPage: 1,
        lastPage: all.length,
        total: counts[path] ?? all.length,
      );
    }
    listCalls++;
    listQueries.add(query);
    return PagedResult(
      items: lists[path] ?? const [],
      currentPage: 1,
      lastPage: 1,
      total: (lists[path] ?? const []).length,
    );
  }

  @override
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic> query = const {},
  }) async {
    getCalls++;
    getQueries.add(query);
    return records[path] ?? const {};
  }

  @override
  Future<Map<String, dynamic>> send(
    String method,
    String path,
    Map<String, dynamic> body,
  ) async {
    if (error != null) throw error!;
    sent.add((method: method, path: path, body: body));
    onSend?.call(method, path, body);
    return const {};
  }
}

/// A signed-in user with the given permissions and business options.
AuthUser userWith(
  List<String> permissions, {
  Map<String, bool> features = const {},
  int? representativeId,
}) {
  return AuthUser(
    id: 5,
    name: 'Tester',
    email: 'tester@example.com',
    businessName: 'Alpha Suits',
    roles: const ['Tester'],
    permissions: permissions,
    features: features,
    representativeId: representativeId,
  );
}

/// Remembers the PDFs it was asked to show instead of opening a print dialog.
class FakePdfOutput implements PdfOutput {
  final List<({Uint8List bytes, String name})> shown = [];

  @override
  Future<void> show(Uint8List bytes, String filename) async {
    shown.add((bytes: bytes, name: filename));
  }
}

/// Keeps offline values in memory.
class MemoryOfflineStore extends OfflineStore {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> remove(String key) async => values.remove(key);
}
