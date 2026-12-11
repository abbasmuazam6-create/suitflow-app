import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_controller.dart';
import '../data/outbox_controller.dart';

/// Keeps the upload queue moving for people who have one: it tries when the
/// app opens or returns to the front, and every half minute while records are
/// waiting. People without the queue get nothing started.
class OutboxRunner extends ConsumerStatefulWidget {
  const OutboxRunner({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<OutboxRunner> createState() => _OutboxRunnerState();
}

class _OutboxRunnerState extends ConsumerState<OutboxRunner>
    with WidgetsBindingObserver {
  static const _every = Duration(seconds: 30);
  Timer? _timer;

  bool get _enabled =>
      ref.read(authControllerProvider).value?.offlineQueueEnabled ?? false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_enabled) {
      _flush();
      _timer = Timer.periodic(_every, (_) => _flush());
    }
  }

  void _flush() {
    if (_enabled) ref.read(outboxProvider.notifier).flush();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _flush();
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
