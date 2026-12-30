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

  Future<List<LilycoPlan>> fetchPlans() async {
    final response = await _get('/api/v1/plans');
    final map = _requireMap(response);
    if (map['ok'] != true || _isErrorStatus(response.statusCode)) {
      throw _buildError(map, response.statusCode, '获取套餐列表失败');
    }
    final rawList = map['data'];
    if (rawList is! List) return const [];
    return [
      for (final item in rawList)
        if (item is Map) LilycoPlan.fromJson(Map<String, Object?>.from(item)),
    ];
  }

  Future<LilycoWalletBalance> fetchWalletBalance(String sessionToken) async {
    final response = await _get('/wallet-api/balance', token: sessionToken);
    final map = _requireMap(response);
    if (map['ok'] != true || _isErrorStatus(response.statusCode)) {
      throw _buildError(map, response.statusCode, '获取钱包余额失败');
    }
    return LilycoWalletBalance.fromJson(_nestedMap(map));
  }

  Future<LilycoPriceQuote> quotePlan({
    required String sessionToken,
    required String planCode,
    String coupon = '',
  }) async {
    final response = await _post('/wallet-api/purchase/quote', {
      'plan_code': planCode.trim(),
      'coupon': coupon.trim(),
    }, token: sessionToken);
    final map = _requireMap(response);
    if (map['ok'] != true || _isErrorStatus(response.statusCode)) {
      throw _buildError(map, response.statusCode, '优惠码无效或价格核验失败');
    }
    return LilycoPriceQuote.fromJson(_nestedMap(map));
  }

  Future<void> purchasePlan({
    required String sessionToken,
    required String planCode,
    required String coupon,
    required String reference,
    required int maxPoints,
  }) async {
    final response = await _post('/wallet-api/purchase', {
      'plan_code': planCode.trim(),
      'coupon': coupon.trim(),
      'reference': reference.trim(),
      'max_points': maxPoints,
    }, token: sessionToken);
    final map = _requireMap(response);
    if (map['ok'] != true || _isErrorStatus(response.statusCode)) {
      throw _buildError(map, response.statusCode, '套餐开通失败');
    }
  }

  Future<LilycoAlipayOrder> createAlipayExactOrder({
    required String sessionToken,
    required int amountFen,
    required String reference,
    required String planName,
  }) async {
    final safeFen = amountFen < 100 ? 100 : amountFen;
    final amountCny = double.parse((safeFen / 100.0).toStringAsFixed(2));
    final response = await _post('/wallet-api/api/payments/alipay/intents', {
      'product': 'points_topup',
      'amount_cny': amountCny,
      'amount_fen': safeFen,
      'reference': reference.trim(),
      'mode': 'exact',
      'plan_name': planName.trim(),
      'return_to': 'plans',
    }, token: sessionToken);
    final map = _requireMap(response);
    if (map['ok'] != true || _isErrorStatus(response.statusCode)) {
      throw _buildError(map, response.statusCode, '创建支付宝订单失败');
    }
    final order = LilycoAlipayOrder.fromJson(map);
    final uri = Uri.tryParse(order.paymentUrl);
    if (order.orderNo.isEmpty ||
        uri == null ||
        uri.scheme != 'https' ||
        uri.host != 'openapi.alipay.com') {
      throw const LilycoApiException(
        code: 'E_BAD_PAYMENT_URL',
        message: '支付宝返回了无效的收银台地址',
      );
    }
    return order;
  }

  Future<String> checkAlipayOrder({
    required String sessionToken,
    required String orderNo,
  }) async {
    final encoded = Uri.encodeComponent(orderNo.trim());
    final response = await _post(
      '/wallet-api/api/payments/alipay/orders/$encoded/check',
      const <String, Object?>{},
      token: sessionToken,
    );
    final map = _requireMap(response);
    if (map['ok'] != true || _isErrorStatus(response.statusCode)) {
      throw _buildError(map, response.statusCode, '查询订单状态失败');
    }
    return (map['status'] ?? '').toString().trim();
  }

  Future<LilycoWechatOrder> createWechatExactOrder({
    required String sessionToken,
    required int amountFen,
    required String reference,
    required String planName,
  }) async {
    final safeFen = amountFen < 100 ? 100 : amountFen;
    final alignedFen = ((safeFen + 9) ~/ 10) * 10;
    final response = await _post('/wallet-api/api/payments/wechat/intents', {
      'product': 'points_topup',
      'amount_fen': alignedFen,
      'reference': reference.trim(),
      'mode': 'exact',
      'plan_name': planName.trim(),
    }, token: sessionToken);
    final map = _requireMap(response);
    if (map['ok'] != true || _isErrorStatus(response.statusCode)) {
      throw _buildError(map, response.statusCode, '创建微信收款码失败');
    }
    final order = LilycoWechatOrder.fromJson(map);
    if (order.orderNo.isEmpty ||
        !order.codeUrl.startsWith('weixin://wxpay/bizpayurl?')) {
      throw const LilycoApiException(
        code: 'E_BAD_WECHAT_QR',
        message: '微信返回了无效的收款二维码，请稍后重试',
      );
    }
    return order;
  }

  Future<String> checkWechatOrder({
    required String sessionToken,
    required String orderNo,
  }) async {
    final encoded = Uri.encodeComponent(orderNo.trim());
    final response = await _post(
      '/wallet-api/api/payments/wechat/orders/$encoded/check',
      const <String, Object?>{},
      token: sessionToken,
    );
    final map = _requireMap(response);
    if (map['ok'] != true || _isErrorStatus(response.statusCode)) {
      throw _buildError(map, response.statusCode, '查询微信支付状态失败');
    }
    return (map['status'] ?? '').toString().trim();
  }

  Future<Response<Object?>> _post(
    String path,
    Map<String, Object?> payload, {
    String? token,
  }) async {
    try {
      return await _dio.post<Object?>(
        path,
        data: payload,
        options: _authOptions(token),
      );
    } on DioException catch (error) {
      throw _fromDioError(error);
    }
  }

  Future<Response<Object?>> _get(String path, {String? token}) async {
    try {
      return await _dio.get<Object?>(path, options: _authOptions(token));
    } on DioException catch (error) {
      throw _fromDioError(error);
    }
  }

  Options? _authOptions(String? token) {
    final trimmed = token?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    return Options(headers: {'Authorization': 'Bearer $trimmed'});
  }

  Map<String, Object?> _nestedMap(Map<String, Object?> map) {
    final nested = map['data'];
    if (nested is Map<String, Object?>) return nested;
    if (nested is Map) return Map<String, Object?>.from(nested);
    return map;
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
