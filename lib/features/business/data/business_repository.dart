import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/business_profile.dart';

/// The business's own profile and logo.
abstract class BusinessRepository {
  Future<BusinessProfile> update(Map<String, dynamic> body);

  /// The logo image, or null when the business has none.
  Future<Uint8List?> logo();

  Future<BusinessProfile> uploadLogo(Uint8List bytes, String filename);

  Future<BusinessProfile> removeLogo();
}

class ApiBusinessRepository implements BusinessRepository {
  ApiBusinessRepository(this._dio);

  final Dio _dio;

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  BusinessProfile _profile(Response<Map<String, dynamic>> response) =>
      BusinessProfile.fromJson(response.data!['data'] as Map<String, dynamic>);

  @override
  Future<BusinessProfile> update(Map<String, dynamic> body) => _guard(
        () async => _profile(
          await _dio.put<Map<String, dynamic>>('/business', data: body),
        ),
      );

  @override
  Future<Uint8List?> logo() => _guard(() async {
        try {
          final response = await _dio.get<List<int>>(
            '/business/logo',
            options: Options(responseType: ResponseType.bytes),
          );
          final data = response.data;
          return data == null || data.isEmpty ? null : Uint8List.fromList(data);
        } on DioException catch (error) {
          if (error.response?.statusCode == 404) return null;
          rethrow;
        }
      });

  @override
  Future<BusinessProfile> uploadLogo(Uint8List bytes, String filename) =>
      _guard(
        () async => _profile(
          await _dio.post<Map<String, dynamic>>(
            '/business/logo',
            data: FormData.fromMap({
              'logo': MultipartFile.fromBytes(bytes, filename: filename),
            }),
          ),
        ),
      );

  @override
  Future<BusinessProfile> removeLogo() => _guard(
        () async => _profile(
          await _dio.delete<Map<String, dynamic>>('/business/logo'),
        ),
      );
}

final businessRepositoryProvider = Provider<BusinessRepository>(
  (ref) => ApiBusinessRepository(ref.watch(apiClientProvider)),
);

/// The logo bytes, fetched again only when the logo changes (its version) and
/// kept while the app is open. Null when there is no logo or it cannot be read.
final businessLogoProvider = FutureProvider<Uint8List?>((ref) async {
  final profile = ref.watch(
    authControllerProvider.select((state) => state.value?.profile),
  );
  if (profile == null || !profile.hasLogo) return null;
  ref.keepAlive();
  try {
    return await ref.read(businessRepositoryProvider).logo();
  } on ApiException {
    return null;
  }
});

/// A picture chosen from the phone.
class PickedLogo {
  const PickedLogo(this.bytes, this.name);

  final Uint8List bytes;
  final String name;
}

/// Lets the person choose a logo from the gallery; tests replace it.
abstract class LogoPicker {
  Future<PickedLogo?> pick();
}

class GalleryLogoPicker implements LogoPicker {
  @override
  Future<PickedLogo?> pick() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 900,
      maxHeight: 900,
      imageQuality: 85,
    );
    if (file == null) return null;
    return PickedLogo(await file.readAsBytes(), file.name);
  }
}

final logoPickerProvider = Provider<LogoPicker>((ref) => GalleryLogoPicker());
