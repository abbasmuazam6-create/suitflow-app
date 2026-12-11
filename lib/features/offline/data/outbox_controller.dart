import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/resource_repository.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/storage/offline_store.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/outbox_item.dart';

/// The records saved on the phone while there was no signal. They upload one
/// after another, oldest first. A connection problem stops the run and keeps
/// everything waiting; a refusal from the server marks that one record
/// **failed** with the server's reason, and the person can delete it.
class OutboxController extends AsyncNotifier<List<OutboxItem>> {
  static const _key = 'outbox';
  bool _flushing = false;

  OfflineStore get _store => ref.read(offlineStoreProvider);

  @override
  Future<List<OutboxItem>> build() async {
    // A different person on the same phone has their own queue.
    ref.watch(authControllerProvider.select((s) => s.value?.id));
    final raw = await _store.read(_store.scoped(_key));
    if (raw == null) return const [];
    try {
      return [
        for (final row in (jsonDecode(raw) as List))
          OutboxItem.fromJson(Map<String, dynamic>.from(row as Map)),
      ];
    } catch (_) {
      return const [];
    }
  }

  List<OutboxItem> get _items => state.value ?? const [];

  Future<void> _save(List<OutboxItem> items) async {
    state = AsyncData(items);
    await _store.write(
      _store.scoped(_key),
      jsonEncode([for (final item in items) item.toJson()]),
    );
  }

  Future<void> enqueue(OutboxItem item) async {
    await future;
    await _save([..._items, item]);
  }

  Future<void> delete(String id) async {
    await future;
    await _save([for (final i in _items) if (i.id != id) i]);
  }

  /// Puts a failed record back in the queue and tries again.
  Future<void> retry(String id) async {
    await future;
    await _save([
      for (final i in _items)
        if (i.id == id)
          i.copyWith(state: OutboxState.waiting, clearError: true)
        else
          i,
    ]);
    await flush();
  }

  /// Uploads what is waiting. Safe to call at any time and from anywhere.
  Future<void> flush() async {
    if (_flushing) return;
    _flushing = true;
    try {
      await future;
      final repository = ref.read(resourceRepositoryProvider);
      for (final item in List.of(_items)) {
        if (item.state != OutboxState.waiting) continue;
        try {
          await repository.send(item.method, item.path, item.body);
          await _save([for (final i in _items) if (i.id != item.id) i]);
        } on ApiException catch (error) {
          final code = error.statusCode;
          // No signal, a slow server, an expired sign-in: try again later.
          if (code == null || code == 401 || code >= 500) return;
          await _save([
            for (final i in _items)
              if (i.id == item.id)
                i.copyWith(state: OutboxState.failed, error: _reason(error))
              else
                i,
          ]);
        }
      }
    } finally {
      _flushing = false;
    }
  }

  static String _reason(ApiException error) => error.errors.isNotEmpty
      ? error.errors.values.first.first
      : error.message;
}

final outboxProvider = AsyncNotifierProvider<OutboxController, List<OutboxItem>>(
  OutboxController.new,
);

/// How many records wait for signal, and how many were refused.
({int waiting, int failed}) outboxCounts(List<OutboxItem> items) => (
      waiting: items.where((i) => i.state == OutboxState.waiting).length,
      failed: items.where((i) => i.state == OutboxState.failed).length,
    );
