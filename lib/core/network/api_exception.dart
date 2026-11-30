import 'package:dio/dio.dart';

/// A readable error from the API or the network.
class ApiException implements Exception {
  const ApiException(
    this.message, {
    this.statusCode,
    this.errors = const {},
  });

  final String message;
  final int? statusCode;

  /// Field-level validation errors (Laravel 422 responses).
  final Map<String, List<String>> errors;

  factory ApiException.fromDio(DioException error) {
    final status = error.response?.statusCode;
    final data = error.response?.data;

    if (data is Map<String, dynamic>) {
      final errors = <String, List<String>>{};
      final rawErrors = data['errors'];
      if (rawErrors is Map) {
        rawErrors.forEach((key, value) {
          if (value is List) {
            errors['$key'] = value.map((item) => '$item').toList();
          }
        });
      }
      return ApiException(
        data['message'] as String? ?? 'Something went wrong.',
        statusCode: status,
        errors: errors,
      );
    }

    final message = switch (error.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout =>
        'The server took too long to respond.',
      DioExceptionType.connectionError =>
        'Cannot reach the server. Check your connection.',
      _ => 'Something went wrong.',
    };
    return ApiException(message, statusCode: status);
  }

  @override
  String toString() => message;
}
