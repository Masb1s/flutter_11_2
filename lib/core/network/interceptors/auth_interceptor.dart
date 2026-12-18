import 'package:dio/dio.dart';
import '../../storage/token_storage.dart';

typedef RefreshTokenCallback = Future<String?> Function();

class AuthInterceptor extends QueuedInterceptor {
  final TokenStorage _tokenStorage;
  final Dio _dio;
  final RefreshTokenCallback? refreshTokenCallback;

  AuthInterceptor({
    required TokenStorage tokenStorage,
    required Dio dio,
    this.refreshTokenCallback,
  })  : _tokenStorage = tokenStorage,
        _dio = dio;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final isAuthEndpoint = options.path == '/api/login' ||
        options.path == '/api/register';

    if (!isAuthEndpoint) {
      final token = await _tokenStorage.getAccessToken();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    }

    options.headers['x-api-key'] = 'reqres-free-v1';
    super.onRequest(options, handler);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final statusCode = err.response?.statusCode;
    final alreadyRetried =
        err.requestOptions.extra['__retried'] == true;

    if (statusCode == 401 && !alreadyRetried) {
      final newToken = await _tryRefresh();
      if (newToken != null && newToken.isNotEmpty) {
        try {
          final opts = err.requestOptions;
          opts.extra['__retried'] = true;
          opts.headers['Authorization'] = 'Bearer $newToken';
          final response = await _dio.fetch(opts);
          return handler.resolve(response);
        } catch (_) {
          await _tokenStorage.clear();
          return handler.next(err);
        }
      } else {
        await _tokenStorage.clear();
      }
    }

    super.onError(err, handler);
  }

  Future<String?> _tryRefresh() async {
    if (refreshTokenCallback != null) {
      return refreshTokenCallback!();
    }
    return await _tokenStorage.getAccessToken();
  }
}