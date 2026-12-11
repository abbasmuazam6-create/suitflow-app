import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/widgets/app_button.dart';
import '../domain/module_strings.dart';
import '../../business/presentation/business_logo.dart';

/// Scans barcodes one after another with the camera. Each new code is added
/// to the list with a buzz; a code already scanned is ignored. Done returns
/// the codes.
class BarcodeScanScreen extends StatefulWidget {
  const BarcodeScanScreen({super.key, this.initial = const []});

  final List<String> initial;

  @override
  State<BarcodeScanScreen> createState() => _BarcodeScanScreenState();
}

class _BarcodeScanScreenState extends State<BarcodeScanScreen> {
  final MobileScannerController _controller = MobileScannerController();
  late final List<String> _codes = [...widget.initial];
  late final Set<String> _seen = {...widget.initial};

  /// The last thing the camera saw: a new code (green tick) or one already
  /// scanned (amber), shown briefly on the aiming frame.
  String? _flashCode;
  bool _flashNew = true;
  Timer? _flashTimer;

  void _flash(String code, {required bool isNew}) {
    _flashTimer?.cancel();
    setState(() {
      _flashCode = code;
      _flashNew = isNew;
    });
    _flashTimer = Timer(const Duration(milliseconds: 1200), () {
      if (mounted) setState(() => _flashCode = null);
    });
  }

  @override
  void dispose() {
    _flashTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _restart() async {
    try {
      await _controller.stop();
    } catch (_) {
      // Nothing was running; start below.
    }
    try {
      await _controller.start();
    } catch (_) {
      // The error view shows what went wrong.
    }
    if (mounted) setState(() {});
  }

  void _onDetect(BarcodeCapture capture) {
    for (final barcode in capture.barcodes) {
      final value = barcode.rawValue?.trim();
      if (value == null || value.isEmpty) continue;
      if (_seen.add(value)) {
        _codes.add(value);
        HapticFeedback.mediumImpact();
        _flash(value, isNew: true);
      } else if (_flashCode != value) {
        _flash(value, isNew: false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: BrandedAppBar(
        title: strings.word('scan'),
        actions: [
          IconButton(
            tooltip: strings.word('torch'),
            icon: const Icon(Icons.flashlight_on_outlined),
            onPressed: _controller.toggleTorch,
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                MobileScanner(
                  controller: _controller,
                  onDetect: _onDetect,
                  errorBuilder: (context, error, _) => _ScanProblem(
                    error: error,
                    onRetry: _restart,
                  ),
                ),
                _ScanFrame(
                  code: _flashCode,
                  isNew: _flashNew,
                  label: strings.word(_flashNew ? 'scan_added' : 'scan_duplicate'),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_codes.length} ${strings.word('scanned')}',
                  key: const Key('scan-count'),
                  style: theme.textTheme.titleMedium,
                ),
                if (_codes.isNotEmpty)
                  Wrap(
                    spacing: AppSpacing.xs,
                    children: [
                      for (final code in _codes.reversed.take(4))
                        Chip(
                          avatar: const Icon(
                            Icons.check_circle,
                            color: AppColors.success,
                          ),
                          label: Text(code),
                        ),
                    ],
                  ),
                const SizedBox(height: AppSpacing.md),
                AppButton(
                  key: const Key('scan-done'),
                  label: strings.word('done'),
                  onPressed: () => Navigator.of(context).pop(_codes),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// What the camera could not do, in words the person can act on, with the
/// phone's own detail underneath so a problem can be traced.
class _ScanProblem extends StatelessWidget {
  const _ScanProblem({required this.error, required this.onRetry});

  final MobileScannerException error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final theme = Theme.of(context);
    final key = switch (error.errorCode) {
      MobileScannerErrorCode.permissionDenied => 'scan_permission',
      MobileScannerErrorCode.unsupported => 'scan_unsupported',
      _ => 'scan_failed',
    };
    final detail = error.errorDetails?.message;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.no_photography_outlined,
              size: AppSizes.stateIcon,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              strings.word(key),
              key: const Key('scan-problem'),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            if (detail != null && detail.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                detail,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            AppButton(
              key: const Key('scan-retry'),
              label: strings.retry,
              quiet: true,
              onPressed: onRetry,
            ),
          ],
        ),
      ),
    );
  }
}

/// The aiming frame over the camera. It is white while waiting, turns green
/// with a tick and the code when a new barcode is read, and amber when the
/// code was already scanned.
class _ScanFrame extends StatelessWidget {
  const _ScanFrame({
    required this.code,
    required this.isNew,
    required this.label,
  });

  final String? code;
  final bool isNew;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hit = code != null;
    final color = !hit
        ? AppColors.onHeader
        : (isNew ? AppColors.success : AppColors.amber);

    return IgnorePointer(
      child: Center(
        child: AnimatedContainer(
          key: const Key('scan-frame'),
          duration: const Duration(milliseconds: 150),
          width: AppSizes.scanFrameWidth,
          height: AppSizes.scanFrameHeight,
          decoration: BoxDecoration(
            color: hit ? color.withValues(alpha: 0.18) : null,
            borderRadius: BorderRadius.circular(AppRadii.lg),
            border: Border.all(color: color, width: AppSizes.scanFrameBorder),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              // The aiming line.
              Container(
                height: AppSizes.scanFrameBorder / 2,
                margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                color: color,
              ),
              if (hit)
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isNew ? Icons.check_circle : Icons.info_outline,
                      key: Key(isNew ? 'scan-tick' : 'scan-dup'),
                      color: color,
                      size: AppSizes.scanTick,
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.midnight.withValues(alpha: 0.75),
                        borderRadius: BorderRadius.circular(AppRadii.sm),
                      ),
                      child: Text(
                        '$label  $code',
                        key: const Key('scan-flash-code'),
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: AppColors.onHeader,
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
