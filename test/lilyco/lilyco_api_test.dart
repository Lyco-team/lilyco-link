import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:fl_clash/lilyco/lilyco_api.dart';
import 'package:fl_clash/lilyco/lilyco_config.dart';
import 'package:fl_clash/lilyco/lilyco_models.dart';
import 'package:flutter_test/flutter_test.dart';

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => _handler(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonBody(Object data, int statusCode) {
  return ResponseBody.fromString(
    json.encode(data),
    statusCode,
    headers: const {
      Headers.contentTypeHeader: ['application/json; charset=utf-8'],
    },
  );
}

Dio _mockDio(Future<ResponseBody> Function(RequestOptions options) handler) {
  final dio = Dio(
    BaseOptions(baseUrl: LilycoConfig.apiBaseUrl, validateStatus: (_) => true),
  );
  dio.httpClientAdapter = _StubAdapter(handler);
  return dio;
}

void main() {
  group('LilycoModels', () {
    test('picks highest-remaining active subscription line', () {
      final now = DateTime.utc(2026, 12, 25);
      final futureEpoch =
          DateTime.utc(2027, 2, 1).millisecondsSinceEpoch ~/ 1000;
      final pastEpoch = DateTime.utc(2026, 1, 1).millisecondsSinceEpoch ~/ 1000;
      final profile = LilycoProfile.fromApiJson({
        'user': {
          'username': 'alice',
          'email': 'alice@example.com',
          'plan_name': '未开通',
          'total_bytes': 0,
          'expire_at': 0,
        },
        'used_bytes': 0,
        'sub_path': '/api/v1/client/subscribe?token=main_tok',
        'subscriptions': [
          {
            'id': 0,
            'main': true,
            'plan': '未开通',
            'label': '',
            'paused': false,
            'enabled': true,
            'used': 0,
            'total': 0,
            'expires': 0,
            'path': '/api/v1/client/subscribe?token=main_tok',
          },
          {
            'id': 1,
            'main': false,
            'plan': 'Go',
            'label': 'old',
            'paused': false,
            'enabled': true,
            'used': 100,
            'total': 1000,
            'expires': pastEpoch,
            'path': '/api/v1/client/subscribe?token=expired_tok',
          },
          {
            'id': 2,
            'main': false,
            'plan': 'Plus',
            'label': 'HK',
            'paused': false,
            'enabled': true,
            'used': 200,
            'total': 1000,
            'expires': futureEpoch,
            'path': '/api/v1/client/subscribe?token=plus_tok',
          },
        ],
      });

      expect(profile.hasActivePlanAt(now), isTrue);
      expect(profile.bestLineAt(now)?.id, 2);
      expect(profile.effectivePlanName, 'Plus · HK');
      expect(profile.effectiveRemainingBytes, 800);
      expect(profile.usageRatio, closeTo(0.2, 0.001));
      expect(
        profile.resolveSubUrl(now: now),
        'https://sub.lilyco42.top/api/v1/client/subscribe?token=plus_tok',
      );
      final roundTrip = LilycoProfile.fromApiJson(profile.toJson());
      expect(roundTrip.username, 'alice');
      expect(roundTrip.lines.length, 3);
    });

    test('handles empty or absolute subscription URLs safely', () {
      const empty = LilycoProfile(
        username: 'bob',
        email: '',
        planName: '',
        usedBytes: 0,
        totalBytes: 0,
        expireAt: 0,
        subPath: '/api/v1/client/subscribe?token=',
      );
      expect(empty.hasActivePlan, isFalse);
      expect(empty.resolveSubUrl(), isNull);

      const abs = LilycoProfile(
        username: 'bob',
        email: '',
        planName: 'Go',
        usedBytes: 0,
        totalBytes: 1024,
        expireAt: 0,
        subPath: 'https://custom.example/sub?token=abc',
      );
      expect(abs.resolveSubUrl(), 'https://custom.example/sub?token=abc');
    });

    test('formats traffic bytes and dates cleanly', () {
      expect(formatTrafficBytes(0), '0 B');
      expect(formatTrafficBytes(512), '512 B');
      expect(formatTrafficBytes(1536), '1.5 KB');
      expect(formatTrafficBytes(1073741824), '1.0 GB');
      expect(formatTrafficBytes(150 * 1073741824), '150 GB');
      expect(formatTrafficBytes(220 * 1073741824 - 90465207), '219.92 GB');
      expect(formatExpireDate(0, zh: true), '未设置');
      expect(formatExpireDate(0, zh: false), 'N/A');
      expect(
        formatExpireDate(1798761600, zh: true),
        matches(r'^\d{4}-\d{2}-\d{2}$'),
      );
    });

    test('detects expired and quota-exhausted plans', () {
      final now = DateTime.utc(2026, 12, 27);
      final past = DateTime.utc(2026, 12, 1).millisecondsSinceEpoch ~/ 1000;
      final future = DateTime.utc(2027, 1, 20).millisecondsSinceEpoch ~/ 1000;

      final expired = LilycoProfile(
        username: 'exp',
        email: '',
        planName: 'Plus',
        usedBytes: 100,
        totalBytes: 1000,
        expireAt: past,
        subPath: '/api/v1/client/subscribe?token=x',
      );
      expect(expired.hasActivePlanAt(now), isFalse);
      expect(expired.isExpiredAt(now), isTrue);
      expect(expired.isQuotaExhaustedAt(now), isFalse);

      final exhausted = LilycoProfile(
        username: 'full',
        email: '',
        planName: 'Go',
        usedBytes: 1000,
        totalBytes: 1000,
        expireAt: future,
        subPath: '/api/v1/client/subscribe?token=y',
      );
      expect(exhausted.hasActivePlanAt(now), isFalse);
      expect(exhausted.isExpiredAt(now), isFalse);
      expect(exhausted.isQuotaExhaustedAt(now), isTrue);
    });

    test('provides Chinese and English copy', () {
      const zh = LilycoCopy(zh: true);
      const en = LilycoCopy(zh: false);
      expect(zh.brandTitle, 'Lilyco Link');
      expect(zh.loginTab, '登录');
      expect(en.loginTab, 'Sign In');
      expect(zh.connected, contains('已保护'));
      expect(en.connected, contains('Connected'));
    });
  });

  group('LilycoApi', () {
    test('login parses session token and username', () async {
      final api = LilycoApi(
        dio: _mockDio((options) async {
          expect(options.path, '/api/v1/auth/password/login');
          return _jsonBody({
            'ok': true,
            'sub_token': 'ls2.test_token',
            'username': 'lilyco42',
          }, 200);
        }),
      );
      final result = await api.login(
        account: 'lilyco42',
        password: 'secret123',
      );
      expect(result.sessionToken, 'ls2.test_token');
      expect(result.username, 'lilyco42');
    });

    test('register parses 201 payload and surfaces 409 error', () async {
      final okApi = LilycoApi(
        dio: _mockDio((options) async {
          expect(options.path, '/api/v1/auth/register');
          return _jsonBody({
            'ok': true,
            'data': {'sub_token': 'ls2.new_user', 'username': 'newbie'},
            'email_confirmation_required': true,
          }, 201);
        }),
      );
      final res = await okApi.register(
        username: 'newbie',
        email: 'newbie@example.com',
        password: 'password123',
      );
      expect(res.sessionToken, 'ls2.new_user');
      expect(res.emailConfirmationRequired, isTrue);

      final dupApi = LilycoApi(
        dio: _mockDio((_) async {
          return _jsonBody({
            'ok': false,
            'code': 'E_EXISTS',
            'message': '用户名或邮箱已被使用',
          }, 409);
        }),
      );
      expect(
        () => dupApi.register(
          username: 'newbie',
          email: '',
          password: 'password123',
        ),
        throwsA(
          isA<LilycoApiException>()
              .having((e) => e.code, 'code', 'E_EXISTS')
              .having((e) => e.statusCode, 'statusCode', 409),
        ),
      );
    });

    test('fetchProfile parses profile and throws on 401 or timeout', () async {
      final api = LilycoApi(
        dio: _mockDio((options) async {
          expect(options.path, '/api/v1/me/ls2.abc');
          return _jsonBody({
            'user': {
              'username': 'alice',
              'email': 'a@b.c',
              'plan_name': 'Go',
              'total_bytes': 107374182400,
              'expire_at': 1893456000,
            },
            'used_bytes': 1073741824,
            'sub_path': '/api/v1/client/subscribe?token=sub_xyz',
            'subscriptions': const <Object?>[],
          }, 200);
        }),
      );
      final profile = await api.fetchProfile('ls2.abc');
      expect(profile.username, 'alice');
      expect(profile.effectivePlanName, 'Go');

      final unauthApi = LilycoApi(
        dio: _mockDio((_) async {
          return _jsonBody({'ok': false, 'code': 'E_UNAUTHORIZED'}, 401);
        }),
      );
      expect(
        () => unauthApi.fetchProfile('bad'),
        throwsA(
          isA<LilycoApiException>().having((e) => e.statusCode, 'status', 401),
        ),
      );

      final timeoutApi = LilycoApi(
        dio: _mockDio((options) {
          throw DioException.connectionTimeout(
            timeout: const Duration(seconds: 5),
            requestOptions: options,
          );
        }),
      );
      expect(
        () => timeoutApi.fetchProfile('any'),
        throwsA(
          isA<LilycoApiException>().having((e) => e.code, 'code', 'E_NETWORK'),
        ),
      );
    });

    test(
      'fetches plans, wallet balance, quote, purchase & Alipay exact order',
      () async {
        final api = LilycoApi(
          dio: _mockDio((options) async {
            switch (options.path) {
              case '/api/v1/plans':
                return _jsonBody({
                  'ok': true,
                  'data': [
                    {
                      'id': 15,
                      'code': 'lite_30d',
                      'name': '尝鲜体验卡',
                      'tagline': '日本 87ms',
                      'price_cny': 14.9,
                      'traffic_gb': 50,
                      'duration_days': 30,
                      'speed_limit_mbps': 30,
                      'featured': 0,
                    },
                    {
                      'id': 10,
                      'code': 'go_30d',
                      'name': 'AI 主力卡',
                      'tagline': '日本 87ms + 美国双线',
                      'price_cny': 29.9,
                      'traffic_gb': 180,
                      'duration_days': 30,
                      'speed_limit_mbps': 80,
                      'featured': 1,
                    },
                  ],
                }, 200);
              case '/wallet-api/balance':
                expect(options.headers['Authorization'], 'Bearer ls2.tok');
                return _jsonBody({
                  'ok': true,
                  'data': {
                    'balance': 120,
                    'paid_balance': 100,
                    'bonus_balance': 20,
                  },
                }, 200);
              case '/wallet-api/purchase/quote':
                return _jsonBody({
                  'ok': true,
                  'data': {'amount_fen': 2392, 'points': 239},
                }, 200);
              case '/wallet-api/purchase':
                return _jsonBody({
                  'ok': true,
                  'data': {'order_no': 'W123', 'points_spent': 239},
                }, 200);
              case '/wallet-api/api/payments/alipay/intents':
                final body = options.data! as Map<String, Object?>;
                expect(body['mode'], 'exact');
                return _jsonBody({
                  'ok': true,
                  'order_no': 'AP123456',
                  'payment_url': 'https://openapi.alipay.com/gateway.do?x=1',
                  'amount_fen': 1390,
                  'points_credit': 139,
                }, 200);
              case '/wallet-api/api/payments/alipay/orders/AP123456/check':
                return _jsonBody({'ok': true, 'status': 'paid'}, 200);
              case '/wallet-api/api/payments/wechat/intents':
                final body = options.data! as Map<String, Object?>;
                expect(body['mode'], 'exact');
                return _jsonBody({
                  'ok': true,
                  'order_no': 'WX123456',
                  'code_url': 'weixin://wxpay/bizpayurl?pr=TESTQR01',
                  'amount_fen': 1890,
                  'points_credit': 189,
                }, 200);
              case '/wallet-api/api/payments/wechat/orders/WX123456/check':
                return _jsonBody({'ok': true, 'status': 'paid'}, 200);
              default:
                return _jsonBody({'ok': false}, 404);
            }
          }),
        );

        final plans = await api.fetchPlans();
        expect(plans.length, 2);
        expect(plans.first.code, 'lite_30d');
        expect(plans.first.basePoints, 149);
        expect(plans.last.featured, isTrue);

        final balance = await api.fetchWalletBalance('ls2.tok');
        expect(balance.paidBalance, 100);
        expect(balance.bonusBalance, 20);

        final quote = await api.quotePlan(
          sessionToken: 'ls2.tok',
          planCode: 'go_30d',
          coupon: 'WELCOME20',
        );
        expect(quote.points, 239);
        expect(quote.priceCny, closeTo(23.92, 0.001));

        await api.purchasePlan(
          sessionToken: 'ls2.tok',
          planCode: 'go_30d',
          coupon: 'WELCOME20',
          reference: 'ref_1',
          maxPoints: 239,
        );

        final order = await api.createAlipayExactOrder(
          sessionToken: 'ls2.tok',
          amountFen: 1390,
          reference: 'ali_1',
          planName: 'AI 主力卡',
        );
        expect(order.orderNo, 'AP123456');
        expect(order.pointsCredit, 139);

        final status = await api.checkAlipayOrder(
          sessionToken: 'ls2.tok',
          orderNo: 'AP123456',
        );
        expect(status, 'paid');

        final wxOrder = await api.createWechatExactOrder(
          sessionToken: 'ls2.tok',
          amountFen: 1890,
          reference: 'wx_1',
          planName: 'AI 主力卡',
        );
        expect(wxOrder.orderNo, 'WX123456');
        expect(wxOrder.codeUrl, startsWith('weixin://wxpay/bizpayurl?'));
        expect(wxOrder.pointsCredit, 189);

        final wxStatus = await api.checkWechatOrder(
          sessionToken: 'ls2.tok',
          orderNo: 'WX123456',
        );
        expect(wxStatus, 'paid');

        final badWxApi = LilycoApi(
          dio: _mockDio(
            (_) async => _jsonBody({
              'ok': true,
              'order_no': 'WX999',
              'code_url': 'https://evil.example/qr',
            }, 200),
          ),
        );
        expect(
          () => badWxApi.createWechatExactOrder(
            sessionToken: 'ls2.tok',
            amountFen: 100,
            reference: 'wx_bad',
            planName: 'Test',
          ),
          throwsA(
            isA<LilycoApiException>().having(
              (e) => e.code,
              'code',
              'E_BAD_WECHAT_QR',
            ),
          ),
        );

        final badHostApi = LilycoApi(
          dio: _mockDio(
            (_) async => _jsonBody({
              'ok': true,
              'order_no': 'AP999',
              'payment_url': 'https://evil.example/pay',
            }, 200),
          ),
        );
        expect(
          () => badHostApi.createAlipayExactOrder(
            sessionToken: 'ls2.tok',
            amountFen: 100,
            reference: 'ali_bad',
            planName: 'Test',
          ),
          throwsA(
            isA<LilycoApiException>().having(
              (e) => e.code,
              'code',
              'E_BAD_PAYMENT_URL',
            ),
          ),
        );
      },
    );
  });
}
