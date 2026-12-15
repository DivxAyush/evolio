class AppException implements Exception {
  const AppException({
    required this.message,
    this.code = 'UNKNOWN_ERROR',
    this.statusCode,
    this.fieldErrors = const {},
  });

  final String message;
  final String code;
  final int? statusCode;
  final Map<String, String> fieldErrors;

  @override
  String toString() => 'AppException($code): $message';
}

class NetworkOfflineException extends AppException {
  const NetworkOfflineException([
    String message = 'No internet connection. Check your network and try again.',
  ]) : super(message: message, code: 'OFFLINE');
}

class TimeoutAppException extends AppException {
  const TimeoutAppException([
    String message =
        'Server is taking a bit longer to respond. Please try again.',
  ]) : super(message: message, code: 'TIMEOUT');
}

class ValidationAppException extends AppException {
  const ValidationAppException({
    required super.message,
    super.fieldErrors = const {},
  }) : super(code: 'VALIDATION_ERROR', statusCode: 400);
}

class UnauthorizedAppException extends AppException {
  const UnauthorizedAppException([
    String message = 'Your session has expired. Please sign in again.',
    String code = 'UNAUTHORIZED',
  ]) : super(message: message, code: code, statusCode: 401);
}

class RateLimitAppException extends AppException {
  const RateLimitAppException([
    String message = 'Too many requests. Please wait a moment and try again.',
    String code = 'RATE_LIMIT_EXCEEDED',
  ]) : super(message: message, code: code, statusCode: 429);
}
