import 'dart:convert';

import '../network/api_exception.dart';
import '../storage/offline_store.dart';
import 'resource_repository.dart';

/// Keeps the lists a representative needs in the field (products, customers,
/// stock, recent sales) on the phone each time they load, and answers from
/// that copy when there is no signal. Only a connection problem falls back;
/// a refusal from the server is still shown.
class OfflineReadRepository implements ResourceRepository {
  OfflineReadRepository(this._inner, this._store);

  /// Lists worth having without signal.
  static const savedPaths = {'products', 'customers', 'stock-items', 'sales'};

  final ResourceRepository _inner;
  final OfflineStore _store;

  String _key(String path, Map<String, dynamic> query, int page) {
    final names = query.keys.where((n) => n != 'per_page').toList()..sort();
    return _store.scoped(
      'list:${[path, page, for (final n in names) '$n=${query[n]}'].join('|')}',
    );
  }

  @override
  Future<PagedResult> list(
    String path, {
    Map<String, dynamic> query = const {},
    int page = 1,
  }) async {
    if (!savedPaths.contains(path) || _store.owner == null) {
      return _inner.list(path, query: query, page: page);
    }
    final key = _key(path, query, page);
    try {
      final result = await _inner.list(path, query: query, page: page);
      await _store.write(
        key,
        jsonEncode({
          'items': result.items,
          'current': result.currentPage,
          'last': result.lastPage,
          'total': result.total,
        }),
      );
      return result;
    } on ApiException catch (error) {
      if (error.statusCode != null) rethrow;
      final saved = await _store.read(key);
      if (saved == null) rethrow;
      try {
        final map = jsonDecode(saved) as Map<String, dynamic>;
        return PagedResult(
          items: [
            for (final row in (map['items'] as List))
              Map<String, dynamic>.from(row as Map),
          ],
          currentPage: map['current'] as int,
          lastPage: map['last'] as int,
          total: map['total'] as int?,
        );
      } catch (_) {
        rethrow;
      }
    }
  }

  @override
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic> query = const {},
  }) =>
      _inner.get(path, query: query);

  @override
  Future<Map<String, dynamic>> send(
    String method,
    String path,
    Map<String, dynamic> body,
  ) =>
      _inner.send(method, path, body);

  @override
  void clearCache() => _inner.clearCache();
}
