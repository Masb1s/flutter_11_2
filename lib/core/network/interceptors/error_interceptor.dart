import 'package:dio/dio.dart';

class AppException implements Exception {
  final String message;
  final int? statusCode;
  final DioExceptionType? type;

  AppException(this.message, {this.statusCode, this.type});

  @override
  String toString() => message;
}

class ErrorInterceptor extends Interceptor {
  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final appException = _mapError(err);
    handler.reject(
      DioException(
        requestOptions: err.requestOptions,
        response: err.response,
        type: err.type,
        error: appException,
        message: appException.message,
      ),
    );
  }

  AppException _mapError(DioException err) {
    switch (err.type) {
      case DioExceptionType.connectionTimeout:
        return AppException('Час з\'єднання вичерпано',
            type: DioExceptionType.connectionTimeout);
      case DioExceptionType.sendTimeout:
        return AppException('Час відправки вичерпано',
            type: DioExceptionType.sendTimeout);
      case DioExceptionType.receiveTimeout:
        return AppException('Час отримання вичерпано',
            type: DioExceptionType.receiveTimeout);
      case DioExceptionType.badResponse:
        return _mapBadResponse(err);
      case DioExceptionType.cancel:
        return AppException('Запит скасовано',
            type: DioExceptionType.cancel);
      case DioExceptionType.connectionError:
        return AppException('Немає з\'єднання з сервером',
            type: DioExceptionType.connectionError);
      case DioExceptionType.badCertificate:
        return AppException('Проблема з сертифікатом сервера',
            type: DioExceptionType.badCertificate);
      case DioExceptionType.unknown:
      default:
        return AppException('Невідома помилка: ${err.message}',
            type: err.type);
    }
  }

  AppException _mapBadResponse(DioException err) {
    final status = err.response?.statusCode;
    final data = err.response?.data;

    if (data is Map<String, dynamic>) {
      final serverMsg = data['error']?.toString();
      if (serverMsg != null && serverMsg.isNotEmpty) {
        return AppException(serverMsg, statusCode: status);
      }
    }

    switch (status) {
      case 400:
        return AppException('Некоректний запит', statusCode: status);
      case 401:
        return AppException('Невірний email або пароль', statusCode: status);
      case 403:
        return AppException('Доступ заборонено', statusCode: status);
      case 404:
        return AppException('Ресурс не знайдено', statusCode: status);
      case 422:
        return AppException('Помилка валідації', statusCode: status);
      case 429:
        return AppException('Забагато запитів', statusCode: status);
      default:
        if (status != null && status >= 500) {
          return AppException('Помилка сервера ($status)',
              statusCode: status);
        }
        return AppException('Помилка запиту ($status)',
            statusCode: status);
    }
  }
}