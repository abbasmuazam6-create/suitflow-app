import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/resource_repository.dart';

/// The numbers behind the home screen (`GET dashboard`). The API only sends
/// the blocks the signed-in person may see.
final dashboardProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) {
  return ref.watch(resourceRepositoryProvider).get('dashboard');
});
