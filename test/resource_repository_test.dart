import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suitflow_app/core/data/resource_repository.dart';

/// Records the address of every request and answers with an empty list.
class _RecordingAdapter implements HttpClientAdapter {
  final List<Uri> uris = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    uris.add(options.uri);
    return ResponseBody.fromString(
      jsonEncode({'data': <Object?>[]}),
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('module paths are joined to the API address with a slash', () async {
    final adapter = _RecordingAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'http://10.0.2.2:8000/api/v1'))
      ..httpClientAdapter = adapter;
    final repository = ApiResourceRepository(dio);

    await repository.list('sales');
    await repository.list('production/batches');
    await repository.get('customers/1/ledger');
    await repository.send('POST', 'recoveries', {'amount': 1});
    await repository.list('/users');

    expect(
      adapter.uris.map((u) => u.path),
      [
        '/api/v1/sales',
        '/api/v1/production/batches',
        '/api/v1/customers/1/ledger',
        '/api/v1/recoveries',
        '/api/v1/users',
      ],
    );
  });
}
