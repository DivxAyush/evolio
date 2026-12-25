import 'dart:async';
import 'dart:io';
import 'package:dio/dio.dart';
import '../config/app_config.dart';
import '../errors/app_exception.dart';
import '../storage/secure_storage_service.dart';

class DioClient {
  DioClient({
    required SecureStorageService secureStorage,
    required void Function() onSessionInvalidated,
    void Function()? onNetworkOffline,
    void Function()? onNetworkOnline,
  })  : _secureStorage = secureStorage,
        _onSessionInvalidated = onSessionInvalidated,
        _onNetworkOffline = onNetworkOffline,
        _onNetworkOnline = onNetworkOnline {
    _dio = Dio(
      BaseOptions(
        baseUrl: AppConfig.apiBaseUrl,
        connectTimeout: AppConfig.connectTimeout,
        receiveTimeout: AppConfig.receiveTimeout,
        headers: {
          'Accept': 'application/json',
        },
      ),
    );

    _refreshDio = Dio(
      BaseOptions(
        baseUrl: AppConfig.apiBaseUrl,
        connectTimeout: AppConfig.connectTimeout,
        receiveTimeout: AppConfig.receiveTimeout,
        headers: {
          'Accept': 'application/json',
        },
      ),
    );

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _secureStorage.getAccessToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onResponse: (response, handler) {
          _onNetworkOnline?.call();
          handler.next(response);
        },
        onError: (error, handler) async {
          if (error.type == DioExceptionType.connectionError ||
              error.error is SocketException) {
            _onNetworkOffline?.call();
          }
          final statusCode = error.response?.statusCode;
          final requestOptions = error.requestOptions;
          final path = requestOptions.path;

          final isAuthEndpoint = path.contains('/auth/login') ||
              path.contains('/auth/register') ||
              path.contains('/auth/refresh');
          final alreadyRetried = requestOptions.extra['retried'] == true;

          if (statusCode == 401 && !isAuthEndpoint && !alreadyRetried) {
            final refreshed = await _tryRefreshSession();
            if (refreshed) {
              final newToken = await _secureStorage.getAccessToken();
              requestOptions.headers['Authorization'] = 'Bearer $newToken';
              requestOptions.extra['retried'] = true;

              try {
                final response = await _dio.fetch(requestOptions);
                return handler.resolve(response);
              } on DioException catch (retryErr) {
                return handler.next(retryErr);
              }
            } else {
              await _secureStorage.clearSession();
              _onSessionInvalidated();
            }
          }

          handler.next(error);
        },
      ),
    );
  }

  final SecureStorageService _secureStorage;
  final void Function() _onSessionInvalidated;
  final void Function()? _onNetworkOffline;
  final void Function()? _onNetworkOnline;
  late final Dio _dio;
  late final Dio _refreshDio;
  Completer<bool>? _refreshCompleter;

  Dio get raw => _dio;

  Future<bool> _tryRefreshSession() async {
    if (_refreshCompleter != null) {
      return _refreshCompleter!.future;
    }

    _refreshCompleter = Completer<bool>();
    try {
      final refreshToken = await _secureStorage.getRefreshToken();
      if (refreshToken == null || refreshToken.isEmpty) {
        _refreshCompleter!.complete(false);
        return false;
      }

      final response = await _refreshDio.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: {'refreshToken': refreshToken},
      );

      final data = response.data?['data'] as Map<String, dynamic>?;
      final tokens = data?['tokens'] as Map<String, dynamic>?;
      final user = data?['user'] as Map<String, dynamic>?;

      final newAccess = tokens?['accessToken'] as String?;
      final newRefresh = tokens?['refreshToken'] as String?;
      final userId = user?['id'] as String?;

      if (newAccess == null || newRefresh == null || userId == null) {
        _refreshCompleter!.complete(false);
        return false;
      }

      await _secureStorage.saveSession(
        accessToken: newAccess,
        refreshToken: newRefresh,
        userId: userId,
      );
      _refreshCompleter!.complete(true);
      return true;
    } catch (_) {
      _refreshCompleter!.complete(false);
      return false;
    } finally {
      _refreshCompleter = null;
    }
  }

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        path,
        queryParameters: queryParameters,
        cancelToken: cancelToken,
      );
      return _unwrapData(response.data);
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }

  Future<Map<String, dynamic>> post(
    String path, {
    dynamic data,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        path,
        data: data,
        cancelToken: cancelToken,
      );
      return _unwrapData(response.data);
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }

  Future<Map<String, dynamic>> patch(
    String path, {
    dynamic data,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _dio.patch<Map<String, dynamic>>(
        path,
        data: data,
        cancelToken: cancelToken,
      );
      return _unwrapData(response.data);
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }

  Future<Map<String, dynamic>> put(
    String path, {
    dynamic data,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _dio.put<Map<String, dynamic>>(
        path,
        data: data,
        cancelToken: cancelToken,
      );
      return _unwrapData(response.data);
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }

  Future<Map<String, dynamic>> delete(
    String path, {
    dynamic data,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _dio.delete<Map<String, dynamic>>(
        path,
        data: data,
        cancelToken: cancelToken,
      );
      return _unwrapData(response.data);
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }

  Future<Map<String, dynamic>> uploadImage(
    String path, {
    required File file,
    Map<String, dynamic>? fields,
    CancelToken? cancelToken,
    Duration? receiveTimeout,
  }) async {
    try {
      final fileName = file.path.split(Platform.pathSeparator).last;
      final formData = FormData.fromMap({
        if (fields != null) ...fields,
        'image': await MultipartFile.fromFile(file.path, filename: fileName),
      });

      final response = await _dio.post<Map<String, dynamic>>(
        path,
        data: formData,
        cancelToken: cancelToken,
        options: Options(
          contentType: 'multipart/form-data',
          receiveTimeout: receiveTimeout ?? AppConfig.receiveTimeout,
        ),
      );
      return _unwrapData(response.data);
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }

  Map<String, dynamic> _unwrapData(Map<String, dynamic>? body) {
    if (body == null) return <String, dynamic>{};
    final data = body['data'];
    if (data is Map<String, dynamic>) return data;
    return body;
  }

  static AppException mapDioError(DioException error) {
    if (CancelToken.isCancel(error)) {
      return const AppException(message: 'Request cancelled.', code: 'CANCELLED');
    }

    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return const TimeoutAppException();
      case DioExceptionType.connectionError:
        return const NetworkOfflineException();
      case DioExceptionType.badResponse:
        final status = error.response?.statusCode;
        final body = error.response?.data;
        if (body is Map<String, dynamic>) {
          final code = (body['code'] as String?) ?? 'API_ERROR';
          final message = (body['message'] as String?) ?? 'Request failed.';
          final rawErrors = body['errors'];
          final fieldErrors = <String, String>{};
          if (rawErrors is List) {
            for (final item in rawErrors) {
              if (item is Map<String, dynamic>) {
                final field = item['field'] as String?;
                final msg = item['message'] as String?;
                if (field != null && msg != null) {
                  fieldErrors[field] = msg;
                }
              }
            }
          }
          if (status == 400 && code == 'VALIDATION_ERROR') {
            return ValidationAppException(
              message: message,
              fieldErrors: fieldErrors,
            );
          }
          if (status == 401) {
            return UnauthorizedAppException(message, code);
          }
          if (status == 429) {
            return RateLimitAppException(message, code);
          }
          return AppException(
            message: message,
            code: code,
            statusCode: status,
            fieldErrors: fieldErrors,
          );
        }
        return AppException(
          message: 'Server returned an unexpected error.',
          statusCode: status,
        );
      default:
        if (error.error is SocketException) {
          return const NetworkOfflineException();
        }
        return const AppException(
          message: 'Something went wrong. Please try again.',
        );
    }
  }
}
