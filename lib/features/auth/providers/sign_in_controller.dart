import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_factory_qc/data/services/api_service.dart';
import 'package:smart_factory_qc/features/shared/providers/app_state.dart';

/// Handles the sign-in request and exposes loading / error / success
/// through [AsyncValue].
class SignInController extends AsyncNotifier<void> {
  @override
  FutureOr<void> build() {}

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    state = const AsyncLoading();
    try {
      await ref.read(authRepositoryProvider).signIn(
            email: email,
            password: password,
          );
      state = const AsyncData(null);
    } on DioException catch (error, stackTrace) {
      state = AsyncError(_mapDioError(error), stackTrace);
    } catch (error, stackTrace) {
      state = AsyncError(_mapOtherError(error), stackTrace);
    }
  }

  static String _mapDioError(DioException error) {
    final base = error.requestOptions.baseUrl.isNotEmpty
        ? error.requestOptions.baseUrl
        : ApiService.baseUrl;
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.connectionError:
      case DioExceptionType.badCertificate:
      case DioExceptionType.unknown:
        final detail = error.message ?? error.type.name;
        return 'Cannot reach $base — check Wi-Fi or Server Settings. $detail';
      case DioExceptionType.badResponse:
        final status = error.response?.statusCode;
        final body = error.response?.data;
        if (body is Map) {
          final errorText = body['error'];
          if (errorText is String) return errorText;
        }
        return 'Request failed (${status ?? 'unknown'}).';
      default:
        return 'Something went wrong. Please try again.';
    }
  }

  static String _mapOtherError(Object error) {
    if (error is StateError) return error.message.toString();
    return 'Something went wrong. Please try again.';
  }
}

final signInControllerProvider =
    AsyncNotifierProvider<SignInController, void>(SignInController.new);
