import 'package:dio/dio.dart';
import 'package:smart_factory_qc/core/constants/app_constants.dart';
import 'package:smart_factory_qc/data/services/server_config.dart';

class ServerTestResult {
  const ServerTestResult({
    required this.success,
    required this.message,
    required this.normalizedUrl,
  });

  final bool success;
  final String message;
  final String normalizedUrl;
}

class ApiService {
  ApiService({Dio? dio}) : _dio = dio ?? _sharedDio;

  static final Dio _sharedDio = Dio(
    BaseOptions(
      baseUrl: AppConstants.apiBaseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
      headers: {
        'Accept': 'application/json',
      },
    ),
  );

  final Dio _dio;

  static String get baseUrl => _sharedDio.options.baseUrl;

  static void setBaseUrl(String url) {
    _sharedDio.options.baseUrl = url;
  }

  static Future<ServerTestResult> testConnection(String raw) async {
    String normalized;
    try {
      normalized = ServerConfig.normalize(raw);
    } on FormatException catch (error) {
      return ServerTestResult(
        success: false,
        message: error.message,
        normalizedUrl: '',
      );
    }

    final dio = Dio(
      BaseOptions(
        baseUrl: normalized,
        connectTimeout: const Duration(seconds: 5),
        receiveTimeout: const Duration(seconds: 5),
        headers: const {'Accept': 'application/json'},
      ),
    );
    try {
      final response = await dio.get<Map<String, dynamic>>('/health');
      final body = response.data;
      if (response.statusCode == 200 && body?['ok'] == true) {
        final service = body?['service'];
        final label = service is String && service.isNotEmpty
            ? service
            : 'iriv-smart-factory-api';
        return ServerTestResult(
          success: true,
          message: 'Connected - $label',
          normalizedUrl: normalized,
        );
      }
      return ServerTestResult(
        success: false,
        message: 'Server returned an invalid health response.',
        normalizedUrl: normalized,
      );
    } on DioException catch (error) {
      String message;
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.receiveTimeout:
        case DioExceptionType.sendTimeout:
          message =
              'Server did not respond at $normalized. Check the Wi-Fi and the server address.';
        case DioExceptionType.connectionError:
        case DioExceptionType.unknown:
          message =
              'Cannot reach the API at $normalized. Check the Wi-Fi and the server address.';
        case DioExceptionType.badResponse:
          final status = error.response?.statusCode;
          message = 'Request failed (${status ?? 'unknown'}).';
        default:
          message = 'Something went wrong. Please try again.';
      }
      return ServerTestResult(
        success: false,
        message: message,
        normalizedUrl: normalized,
      );
    } catch (_) {
      return ServerTestResult(
        success: false,
        message: 'Something went wrong. Please try again.',
        normalizedUrl: normalized,
      );
    }
  }

  void setToken(String? token) {
    if (token == null || token.isEmpty) {
      _dio.options.headers.remove('Authorization');
    } else {
      _dio.options.headers['Authorization'] = 'Bearer $token';
    }
  }

  Future<List<dynamic>> fetchDeliveries({String? status}) async {
    final response = await _dio.get<List<dynamic>>(
      '/deliveries',
      queryParameters: {
        if (status != null && status.isNotEmpty) 'status': status,
      },
    );
    return response.data ?? const [];
  }

  Future<List<dynamic>> fetchInventory() async {
    final response = await _dio.get<List<dynamic>>('/inventory');
    return response.data ?? const [];
  }

  Future<Map<String, dynamic>> fetchDashboardSummary() async {
    final response = await _dio.get<Map<String, dynamic>>('/dashboard/summary');
    return response.data ?? const {};
  }

  Future<List<dynamic>> fetchProduction() async {
    final response = await _dio.get<List<dynamic>>('/production');
    return response.data ?? const [];
  }

  Future<List<dynamic>> fetchInspections({String? serial}) async {
    final response = await _dio.get<List<dynamic>>(
      '/inspections',
      queryParameters: {
        if (serial != null && serial.isNotEmpty) 'serial': serial,
      },
    );
    return response.data ?? const [];
  }

  Future<Map<String, dynamic>> fetchTrace(String value) async {
    final response = await _dio.get<Map<String, dynamic>>('/trace/$value');
    return response.data ?? const {};
  }

  Future<List<dynamic>> fetchAudit() async {
    final response = await _dio.get<List<dynamic>>('/audit');
    return response.data ?? const [];
  }

  Future<Map<String, dynamic>> submitQc({
    required String deliveryId,
    required Map<String, dynamic> body,
  }) async {
    final response = await _dio.patch<Map<String, dynamic>>(
      '/deliveries/$deliveryId/qc',
      data: body,
    );
    return response.data ?? const {};
  }

  Future<Map<String, dynamic>> releaseDelivery({
    required String deliveryId,
    required String reviewNote,
  }) async {
    final response = await _dio.patch<Map<String, dynamic>>(
      '/deliveries/$deliveryId',
      data: {'status': 'released', 'reviewNote': reviewNote},
    );
    return response.data ?? const {};
  }

  Future<Map<String, dynamic>> submitQcByBatch({
    required String batchNumber,
    required Map<String, dynamic> body,
  }) async {
    final response = await _dio.patch<Map<String, dynamic>>(
      '/deliveries/$batchNumber/qc',
      data: body,
    );
    return response.data ?? const {};
  }

  Future<Map<String, dynamic>> submitInspection({
    required String serial,
    required String batchNo,
    required String machineId,
    required String result,
    required String defectCategory,
    required String? photoUrl,
    required String notes,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/inspections',
      data: {
        'serial': serial,
        'batchNo': batchNo,
        'machineId': machineId,
        'result': result,
        'defectCategory': defectCategory,
        'photoUrl': photoUrl,
        'notes': notes,
      },
    );
    return response.data ?? const {};
  }

  Future<Map<String, dynamic>> uploadPhoto(
      List<int> bytes, String fileName) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/upload',
      data: FormData.fromMap({
        'photo': MultipartFile.fromBytes(bytes, filename: fileName),
      }),
      options: Options(
        headers: {'Content-Type': 'multipart/form-data'},
      ),
    );
    return response.data ?? const {};
  }

  Future<Map<String, dynamic>> login({
    required String username,
    required String password,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/auth/login',
      data: {'email': username.trim().toLowerCase(), 'password': password},
    );
    return response.data ?? const {};
  }
}
