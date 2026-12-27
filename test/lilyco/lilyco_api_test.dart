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
  });
}
