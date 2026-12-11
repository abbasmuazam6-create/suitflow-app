import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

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

  @override
  void dispose() {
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
    var added = false;
    for (final barcode in capture.barcodes) {
      final value = barcode.rawValue?.trim();
      if (value != null && value.isNotEmpty && _seen.add(value)) {
        _codes.add(value);
        added = true;
      }
    }
    if (added) {
      HapticFeedback.mediumImpact();
      setState(() {});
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
            child: MobileScanner(
              controller: _controller,
              onDetect: _onDetect,
              errorBuilder: (context, error, _) => _ScanProblem(
                error: error,
                onRetry: _restart,
              ),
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
                  Text(
                    _codes.reversed.take(3).join('  ·  '),
                    style: theme.textTheme.bodyMedium,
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
