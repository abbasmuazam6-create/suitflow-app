import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/api_client.dart';
import '../network/api_exception.dart';
import '../storage/offline_store.dart';
import 'offline_read_repository.dart';

/// One page of a paginated API list.
class PagedResult {
  const PagedResult({
    required this.items,
    required this.currentPage,
    required this.lastPage,
    this.total,
  });

  final List<Map<String, dynamic>> items;
  final int currentPage;
  final int lastPage;

  /// How many records match in all (every page), when the API says.
  final int? total;

  bool get hasMore => currentPage < lastPage;
}

/// What the module screens need from the API. Every module is a list, a form
/// and a few actions, so one small interface serves them all. Tests fake it.
abstract class ResourceRepository {
  Future<PagedResult> list(
    String path, {
    Map<String, dynamic> query = const {},
    int page = 1,
  });

  /// GET a single record or report. Returns the `data` part of the response.
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic> query = const {},
  });

  /// POST, PUT or PATCH. Returns the `data` part of the response.
  Future<Map<String, dynamic>> send(
    String method,
    String path,
    Map<String, dynamic> body,
  );

  /// Forget anything remembered, so the next read asks the server again.
  /// Only the caching repository remembers; others do nothing.
  void clearCache() {}
}

/// Remembers what the server answered, so a page that was loaded once shows
/// the same data again at once until the person refreshes. Any write (save,
/// edit, delete, action) clears everything, because it may change many pages.
/// A failed read is not remembered.
class CachingResourceRepository implements ResourceRepository {
  CachingResourceRepository(this._inner, {this.maxEntries = 300});

  final ResourceRepository _inner;
  final int maxEntries;

  final Map<String, Future<PagedResult>> _lists = {};
  final Map<String, Future<Map<String, dynamic>>> _records = {};

  String _key(String path, Map<String, dynamic> query, [int? page]) {
    final names = query.keys.toList()..sort();
    return [path, page ?? '', for (final n in names) '$n=${query[n]}'].join('|');
  }

  Future<T> _remember<T>(Map<String, Future<T>> store, String key, Future<T> Function() load) {
    final known = store[key];
    if (known != null) return known;
    if (store.length >= maxEntries) store.remove(store.keys.first);
    final future = load();
    store[key] = future;
    // A failed read is forgotten so the next try asks the server again.
    future.then<void>((_) {}, onError: (Object _, StackTrace _) {
      if (identical(store[key], future)) store.remove(key);
    });
    return future;
  }

  @override
  Future<PagedResult> list(
    String path, {
    Map<String, dynamic> query = const {},
    int page = 1,
  }) =>
      _remember(_lists, _key(path, query, page),
          () => _inner.list(path, query: query, page: page));

  @override
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic> query = const {},
  }) async {
    final data = await _remember(
        _records, _key(path, query), () => _inner.get(path, query: query));
    return Map<String, dynamic>.of(data);
  }

  @override
  Future<Map<String, dynamic>> send(
    String method,
    String path,
    Map<String, dynamic> body,
  ) async {
    try {
      return await _inner.send(method, path, body);
    } finally {
      clearCache();
    }
  }

  @override
  void clearCache() {
    _lists.clear();
    _records.clear();
    _inner.clearCache();
  }
}

class ApiResourceRepository implements ResourceRepository {
  ApiResourceRepository(this._dio);

  final Dio _dio;

  @override
  void clearCache() {}

  @override
  Future<PagedResult> list(
    String path, {
    Map<String, dynamic> query = const {},
    int page = 1,
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        _url(path),
        queryParameters: {...query, 'page': page},
      );
      final body = response.data ?? const <String, dynamic>{};
      final meta = body['meta'];
      final rows = body['data'];
      return PagedResult(
        items: rows is List
            ? [
                for (final row in rows)
                  if (row is Map<String, dynamic>) row,
              ]
            : const [],
        currentPage: meta is Map ? (meta['current_page'] as int? ?? page) : page,
        lastPage: meta is Map ? (meta['last_page'] as int? ?? page) : page,
        total: meta is Map ? meta['total'] as int? : null,
      );
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  @override
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic> query = const {},
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        _url(path),
        queryParameters: query,
      );
      return _payload(response.data);
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  @override
  Future<Map<String, dynamic>> send(
    String method,
    String path,
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await _dio.request<Map<String, dynamic>>(
        _url(path),
        data: body,
        options: Options(method: method),
      );
      return _payload(response.data);
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  /// Dio joins the base address and the path as plain text, so a path without
  /// a leading slash would become `.../api/v1sales`.
  String _url(String path) => path.startsWith('/') ? path : '/$path';

  Map<String, dynamic> _payload(Map<String, dynamic>? body) {
    if (body == null) return const {};
    final data = body['data'];
    if (data is! Map<String, dynamic>) return body;
    // An edit that changed other records says so in `effects`.
    return body['effects'] is List ? {...data, 'effects': body['effects']} : data;
  }
}

final resourceRepositoryProvider = Provider<ResourceRepository>((ref) {
  return CachingResourceRepository(
    OfflineReadRepository(
      ApiResourceRepository(ref.watch(apiClientProvider)),
      ref.watch(offlineStoreProvider),
    ),
  );
});

/// An id the phone makes for each sale or recovery, so a retried upload is
/// saved once on the server.
String newClientUuid() {
  final random = Random.secure();
  final suffix = List.generate(
    12,
    (_) => random.nextInt(36).toRadixString(36),
  ).join();
  return '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}-$suffix';
}
