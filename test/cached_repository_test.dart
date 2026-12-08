import 'package:flutter_test/flutter_test.dart';
import 'package:suitflow_app/core/data/resource_repository.dart';
import 'package:suitflow_app/core/network/api_exception.dart';

class _Counting implements ResourceRepository {
  int lists = 0;
  int gets = 0;
  int sends = 0;
  int clears = 0;
  bool failNext = false;

  @override
  Future<PagedResult> list(
    String path, {
    Map<String, dynamic> query = const {},
    int page = 1,
  }) async {
    lists++;
    return PagedResult(items: [{'n': lists}], currentPage: page, lastPage: 1);
  }

  @override
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic> query = const {},
  }) async {
    gets++;
    if (failNext) {
      failNext = false;
      throw const ApiException('offline');
    }
    return {'n': gets};
  }

  @override
  Future<Map<String, dynamic>> send(
    String method,
    String path,
    Map<String, dynamic> body,
  ) async {
    sends++;
    return const {};
  }

  @override
  void clearCache() => clears++;
}

void main() {
  test('the same list is asked once until refreshed', () async {
    final inner = _Counting();
    final repo = CachingResourceRepository(inner);

    final first = await repo.list('sales', query: {'q': 'a'});
    final again = await repo.list('sales', query: {'q': 'a'});
    expect(inner.lists, 1);
    expect(again.items, first.items);

    await repo.list('sales', query: {'q': 'b'});
    await repo.list('sales', query: {'q': 'a'}, page: 2);
    expect(inner.lists, 3);

    repo.clearCache();
    await repo.list('sales', query: {'q': 'a'});
    expect(inner.lists, 4);
    expect(inner.clears, 1);
  });

  test('a record is remembered and a save clears everything', () async {
    final inner = _Counting();
    final repo = CachingResourceRepository(inner);

    expect((await repo.get('sales/1'))['n'], 1);
    expect((await repo.get('sales/1'))['n'], 1);
    await repo.list('sales');

    await repo.send('PUT', 'sales/1', const {});
    expect((await repo.get('sales/1'))['n'], 2);
    await repo.list('sales');
    expect(inner.lists, 2);
  });

  test('a failed read is not remembered', () async {
    final inner = _Counting()..failNext = true;
    final repo = CachingResourceRepository(inner);

    await expectLater(repo.get('dashboard'), throwsA(isA<ApiException>()));
    expect((await repo.get('dashboard'))['n'], 2);
    expect((await repo.get('dashboard'))['n'], 2);
  });
}
