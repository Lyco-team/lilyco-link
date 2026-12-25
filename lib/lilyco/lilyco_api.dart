import 'package:dio/dio.dart';

import 'lilyco_config.dart';
import 'lilyco_models.dart';

class LilycoApi {
  LilycoApi({Dio? dio, String baseUrl = LilycoConfig.apiBaseUrl})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: baseUrl,
              connectTimeout: LilycoConfig.requestTimeout,
              receiveTimeout: LilycoConfig.requestTimeout,
              sendTimeout: LilycoConfig.requestTimeout,
              headers: const {
                'Accept': 'application/json',
                'Content-Type': 'application/json',
              },
              validateStatus: (_) => true,
            ),
          );

  final Dio _dio;

  Future<LilycoAuthResult> login({
    required String account,
    required String password,
  }) async {
    final response = await _post('/api/v1/auth/password/login', {
      'account': account.trim(),
      'password': password,
    });
    return _parseAuthResponse(response, fallbackUsername: account.trim());
  }

  Future<LilycoAuthResult> register({
    required String username,
    required String email,
    required String password,
  }) async {
    final response = await _post('/api/v1/auth/register', {
      'username': username.trim(),
      'email': email.trim(),
      'password': password,
    });
    return _parseAuthResponse(response, fallbackUsername: username.trim());
  }

  Future<LilycoProfile> fetchProfile(String sessionToken) async {
    final encoded = Uri.encodeComponent(sessionToken.trim());
    final response = await _get('/api/v1/me/$encoded');
    final map = _requireMap(response);
    if (map['ok'] == false || _isErrorStatus(response.statusCode)) {
      throw _buildError(map, response.statusCode, '获取账号信息失败');
    }
    return LilycoProfile.fromApiJson(map);
  }

  Future<Response<Object?>> _post(
    String path,
    Map<String, Object?> payload,
  ) async {
    try {
      return await _dio.post<Object?>(path, data: payload);
    } on DioException catch (error) {
      throw _fromDioError(error);
    }
  }

  Future<Response<Object?>> _get(String path) async {
    try {
      return await _dio.get<Object?>(path);
    } on DioException catch (error) {
      throw _fromDioError(error);
    }
  }

  LilycoAuthResult _parseAuthResponse(
    Response<Object?> response, {
    required String fallbackUsername,
  }) {
    final map = _requireMap(response);
    if (map['ok'] != true || _isErrorStatus(response.statusCode)) {
      throw _buildError(map, response.statusCode, '认证失败，请检查账号和密码');
    }
    final nested = map['data'] is Map
        ? Map<String, Object?>.from(map['data']! as Map)
        : const <String, Object?>{};
    final token = (map['sub_token'] ?? nested['sub_token'] ?? '')
        .toString()
        .trim();
    if (token.isEmpty) {
      throw const LilycoApiException(
        code: 'E_NO_TOKEN',
        message: '服务器未返回有效登录凭证',
      );
    }
    final username =
        (map['username'] ??
                nested['username'] ??
                map['login'] ??
                fallbackUsername)
            .toString()
            .trim();
    return LilycoAuthResult(
      sessionToken: token,
      username: username,
      emailConfirmationRequired: map['email_confirmation_required'] == true,
    );
  }

  Map<String, Object?> _requireMap(Response<Object?> response) {
    final data = response.data;
    if (data is Map<String, Object?>) return data;
    if (data is Map) return Map<String, Object?>.from(data);
    throw LilycoApiException(
      code: 'E_BAD_RESPONSE',
      statusCode: response.statusCode,
      message: '服务器返回格式异常 (HTTP ${response.statusCode ?? 0})',
    );
  }

  bool _isErrorStatus(int? statusCode) =>
      statusCode == null || statusCode < 200 || statusCode >= 300;

  LilycoApiException _buildError(
    Map<String, Object?> map,
    int? statusCode,
    String fallback,
  ) {
    final rawMessage = map['message']?.toString().trim() ?? '';
    final code = map['code']?.toString().trim() ?? 'E_HTTP';
    return LilycoApiException(
      code: code,
      statusCode: statusCode,
      message: rawMessage.isNotEmpty ? rawMessage : fallback,
    );
  }

  LilycoApiException _fromDioError(DioException error) {
    final message = switch (error.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout => '网络连接超时，请检查网络后重试',
      DioExceptionType.connectionError => '无法连接到 Lilyco 服务器，请检查网络',
      _ => '网络请求失败，请稍后重试',
    };
    return LilycoApiException(
      code: 'E_NETWORK',
      statusCode: error.response?.statusCode,
      message: message,
    );
  }
}
