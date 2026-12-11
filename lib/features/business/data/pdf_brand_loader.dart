import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/pdf/pdf_brand.dart';
import '../../auth/presentation/auth_controller.dart';
import 'business_repository.dart';

/// The signed-in business's name, contact details and logo for printing, or
/// null when nobody is signed in. A logo that cannot be read is left out so a
/// PDF still prints.
Future<PdfBrand?> loadPdfBrand(WidgetRef ref) async {
  final user = ref.read(authControllerProvider).value;
  final profile = user?.profile;
  if (profile == null) return null;
  Uint8List? logo;
  try {
    logo = await ref.read(businessLogoProvider.future);
  } catch (_) {
    logo = null;
  }
  return PdfBrand(
    name: profile.name,
    phone: profile.phone,
    email: profile.email,
    address: profile.addressLine,
    taxNumber: profile.taxNumber,
    footerNote: profile.footerNote,
    logo: logo,
  );
}
