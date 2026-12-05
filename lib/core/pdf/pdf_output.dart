import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

/// Hands a finished PDF to the person: print it, share it or save it. A seam
/// so tests do not open the system print dialog.
abstract class PdfOutput {
  Future<void> show(Uint8List bytes, String filename);
}

class SystemPdfOutput implements PdfOutput {
  const SystemPdfOutput();

  @override
  Future<void> show(Uint8List bytes, String filename) {
    return Printing.layoutPdf(onLayout: (_) async => bytes, name: filename);
  }
}

final pdfOutputProvider = Provider<PdfOutput>((ref) => const SystemPdfOutput());
