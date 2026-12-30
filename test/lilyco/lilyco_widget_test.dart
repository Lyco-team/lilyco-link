import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:fl_clash/lilyco/lilyco_api.dart';
import 'package:fl_clash/lilyco/lilyco_auth_view.dart';
import 'package:fl_clash/lilyco/lilyco_config.dart';
import 'package:fl_clash/lilyco/lilyco_gate.dart';
import 'package:fl_clash/lilyco/lilyco_models.dart';
import 'package:fl_clash/lilyco/lilyco_plans_sheet.dart';
import 'package:fl_clash/lilyco/lilyco_simple_home.dart';
import 'package:fl_clash/lilyco/lilyco_state.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_app.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this._handler);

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

LilycoApi _stubApi(
  Future<ResponseBody> Function(RequestOptions options) handler,
) {
  final dio = Dio(
    BaseOptions(baseUrl: LilycoConfig.apiBaseUrl, validateStatus: (_) => true),
  );
  dio.httpClientAdapter = _FakeAdapter(handler);
  return LilycoApi(dio: dio);
}

ResponseBody _json(Object data, int statusCode) => ResponseBody.fromString(
  json.encode(data),
  statusCode,
  headers: const {
    Headers.contentTypeHeader: ['application/json'],
  },
);

class _FixedLilycoController extends LilycoController {
  _FixedLilycoController(this._initial);

  final LilycoSessionState _initial;

  @override
  LilycoSessionState build() => _initial;

  @override
  Future<void> hydrate() async {}
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('LilycoAuthView validates inputs and switches tabs', (
    tester,
  ) async {
    await tester.pumpWidget(
      const TestApp(
        wrapInProviderScope: true,
        locale: Locale('zh'),
        child: LilycoAuthView(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Lilyco Link'), findsOneWidget);
    expect(find.text('登录并自动导入线路'), findsOneWidget);

    await tester.tap(find.text('登录并自动导入线路'));
    await tester.pump();
    expect(find.text('请输入用户名或邮箱'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'lilyco42');
    await tester.enterText(find.byType(TextFormField).last, 'short');
    await tester.tap(find.text('登录并自动导入线路'));
    await tester.pump();
    expect(find.text('密码长度至少为 8 位'), findsOneWidget);

    await tester.tap(find.text('注册'));
    await tester.pumpAndSettle();
    expect(find.text('注册并开始使用'), findsOneWidget);

    await tester.tap(find.byTooltip('显示密码'));
    await tester.pump();
    expect(find.byTooltip('隐藏密码'), findsOneWidget);
  });

  testWidgets('LilycoSimpleHome renders active plan and disconnected state', (
    tester,
  ) async {
    final futureEpoch =
        DateTime.now().add(const Duration(days: 30)).millisecondsSinceEpoch ~/
        1000;
    final profile = LilycoProfile(
      username: 'tester42',
      email: 't@lilyco42.top',
      planName: 'Plus',
      usedBytes: 10 * 1024 * 1024 * 1024,
      totalBytes: 100 * 1024 * 1024 * 1024,
      expireAt: futureEpoch,
      subPath: '/api/v1/client/subscribe?token=tok123',
    );
    await tester.pumpWidget(
      TestApp(
        wrapInProviderScope: true,
        locale: const Locale('zh'),
        overrides: [
          lilycoControllerProvider.overrideWith(
            () => _FixedLilycoController(
              LilycoSessionState(
                initialized: true,
                simpleMode: true,
                sessionToken: 'ls2.valid',
                profile: profile,
                notice: '订阅线路已同步最新配置',
              ),
            ),
          ),
          isStartProvider.overrideWithValue(false),
          runTimeProvider.overrideWithBuild((_, _) => null),
        ],
        child: const LilycoSimpleHome(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Lilyco Link'), findsOneWidget);
    expect(find.text('tester42'), findsOneWidget);
    expect(find.text('Plus'), findsOneWidget);
    expect(find.text('未连接 · 点击启动'), findsOneWidget);
    expect(find.text('订阅线路已同步最新配置'), findsOneWidget);
  });

  testWidgets('LilycoSimpleHome renders connected and no-plan guidance', (
    tester,
  ) async {
    const emptyProfile = LilycoProfile(
      username: 'freebie',
      email: '',
      planName: '',
      usedBytes: 0,
      totalBytes: 0,
      expireAt: 0,
      subPath: '',
    );
    await tester.pumpWidget(
      TestApp(
        wrapInProviderScope: true,
        locale: const Locale('en'),
        overrides: [
          lilycoControllerProvider.overrideWith(
            () => _FixedLilycoController(
              const LilycoSessionState(
                initialized: true,
                simpleMode: true,
                sessionToken: 'ls2.free',
                profile: emptyProfile,
                error: 'No active plan',
              ),
            ),
          ),
          isStartProvider.overrideWithValue(true),
          runTimeProvider.overrideWithBuild((_, _) => 65000),
        ],
        child: const LilycoSimpleHome(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Connected · Tap to Stop'), findsOneWidget);
    expect(find.text('No Active Plan'), findsOneWidget);
    expect(find.text('No active plan'), findsOneWidget);
  });

  testWidgets('LilycoAppGate shows auth when logged out', (tester) async {
    await tester.pumpWidget(
      TestApp(
        wrapInProviderScope: true,
        locale: const Locale('zh'),
        overrides: [
          viewSizeProvider.overrideWithBuild((_, _) => const Size(420, 800)),
          lilycoControllerProvider.overrideWith(
            () => _FixedLilycoController(
              const LilycoSessionState(initialized: true, simpleMode: true),
            ),
          ),
        ],
        child: const LilycoAppGate(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(LilycoAuthView), findsOneWidget);
  });

  testWidgets('LilycoAppGate shows simple home when logged in', (tester) async {
    await tester.pumpWidget(
      TestApp(
        wrapInProviderScope: true,
        locale: const Locale('zh'),
        overrides: [
          viewSizeProvider.overrideWithBuild((_, _) => const Size(420, 800)),
          lilycoControllerProvider.overrideWith(
            () => _FixedLilycoController(
              const LilycoSessionState(
                initialized: true,
                simpleMode: true,
                sessionToken: 'ls2.ok',
              ),
            ),
          ),
          isStartProvider.overrideWithValue(false),
          runTimeProvider.overrideWithBuild((_, _) => null),
        ],
        child: const LilycoAppGate(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(LilycoSimpleHome), findsOneWidget);
  });

  test(
    'LilycoController hydrates cached profile, toggles mode, logs out',
    () async {
      final cached = const LilycoProfile(
        username: 'cached_user',
        email: 'c@example.com',
        planName: 'Go',
        usedBytes: 1024,
        totalBytes: 10240,
        expireAt: 0,
        subPath: '',
      ).toJson();
      SharedPreferences.setMockInitialValues({
        LilycoConfig.prefsTokenKey: 'ls2.cached',
        LilycoConfig.prefsSimpleModeKey: false,
        LilycoConfig.prefsProfileCacheKey: json.encode(cached),
      });

      final container = ProviderContainer(
        overrides: [
          lilycoApiProvider.overrideWithValue(
            _stubApi((_) async => _json({'ok': false, 'message': 'err'}, 500)),
          ),
          isStartProvider.overrideWithValue(false),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(lilycoControllerProvider.notifier);
      await notifier.hydrate();
      final afterHydrate = container.read(lilycoControllerProvider);
      expect(afterHydrate.initialized, isTrue);
      expect(afterHydrate.simpleMode, isFalse);
      expect(afterHydrate.sessionToken, 'ls2.cached');
      expect(afterHydrate.profile?.username, 'cached_user');

      await notifier.setSimpleMode(true);
      expect(container.read(lilycoControllerProvider).simpleMode, isTrue);

      final okLogin = await notifier.login(
        account: 'a',
        password: 'wrongpassword',
      );
      expect(okLogin, isFalse);
      expect(container.read(lilycoControllerProvider).error, 'err');

      final okReg = await notifier.register(
        username: 'newbie',
        email: 'n@example.com',
        password: 'password123',
      );
      expect(okReg, isFalse);
      expect(container.read(lilycoControllerProvider).error, 'err');

      notifier.clearMessages();
      expect(container.read(lilycoControllerProvider).error, isNull);

      await notifier.logout();
      expect(container.read(lilycoControllerProvider).isLoggedIn, isFalse);
    },
  );

  testWidgets(
    'LilycoPlansSheet auto-applies WELCOME20 & renders in-app WeChat QR',
    (tester) async {
      final stub = _stubApi((options) async {
        switch (options.path) {
          case '/api/v1/plans':
            return _json({
              'ok': true,
              'data': [
                {
                  'id': 15,
                  'code': 'lite_30d',
                  'name': '尝鲜体验卡',
                  'tagline': '日本 87ms 低风控节点',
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
                  'tagline': '主推爆款 · 日美双线',
                  'price_cny': 29.9,
                  'traffic_gb': 180,
                  'duration_days': 30,
                  'speed_limit_mbps': 80,
                  'featured': 1,
                },
              ],
            }, 200);
          case '/wallet-api/balance':
            return _json({
              'ok': true,
              'data': {'balance': 50, 'paid_balance': 50, 'bonus_balance': 0},
            }, 200);
          case '/wallet-api/purchase/quote':
            final body = options.data! as Map<String, Object?>;
            final coupon = (body['coupon'] ?? '').toString();
            final pts = coupon == 'WELCOME20' ? 239 : 299;
            return _json({
              'ok': true,
              'data': {'amount_fen': pts * 10, 'points': pts},
            }, 200);
          case '/wallet-api/api/payments/wechat/intents':
            return _json({
              'ok': true,
              'order_no': 'WXINAPP01',
              'code_url': 'weixin://wxpay/bizpayurl?pr=INAPP001',
              'amount_fen': 1890,
              'points_credit': 189,
            }, 200);
          default:
            return _json({'ok': true}, 200);
        }
      });

      await tester.pumpWidget(
        TestApp(
          wrapInProviderScope: true,
          locale: const Locale('zh'),
          overrides: [
            lilycoApiProvider.overrideWithValue(stub),
            lilycoControllerProvider.overrideWith(
              () => _FixedLilycoController(
                const LilycoSessionState(
                  initialized: true,
                  simpleMode: true,
                  sessionToken: 'ls2.test',
                ),
              ),
            ),
          ],
          child: const LilycoPlansSheet(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('选购 AI 加速套餐'), findsOneWidget);
      expect(find.text('尝鲜体验卡'), findsOneWidget);
      expect(find.text('AI 主力卡'), findsOneWidget);
      expect(find.text('微信应用内扫码直购 ¥18.90'), findsOneWidget);

      await tester.tap(find.text('微信应用内扫码直购 ¥18.90'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.textContaining('WXINAPP01'), findsOneWidget);
      expect(find.text('我已付款 · 核对并自动开通'), findsOneWidget);

      await tester.tap(find.text('钱包快充'));
      await tester.pumpAndSettle();
      expect(find.text('微信应用内扫码充值 ¥20'), findsOneWidget);

      await tester.tap(find.text('微信应用内扫码充值 ¥20'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.textContaining('WXINAPP01'), findsOneWidget);
      expect(find.text('我已付款 · 立即刷新余额'), findsOneWidget);

      await tester.ensureVisible(find.text('更换支付方式'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('更换支付方式'));
      await tester.pumpAndSettle();
      expect(find.text('微信应用内扫码充值 ¥20'), findsOneWidget);
    },
  );
}
