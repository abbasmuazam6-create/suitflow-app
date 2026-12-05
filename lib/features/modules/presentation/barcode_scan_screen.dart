import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/widgets/app_button.dart';
import '../domain/module_strings.dart';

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
      appBar: AppBar(
        title: Text(strings.word('scan')),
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
            child: MobileScanner(controller: _controller, onDetect: _onDetect),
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
