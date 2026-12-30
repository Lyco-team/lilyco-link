import 'dart:async';
import 'dart:math';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/qr_code.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'lilyco_api.dart';
import 'lilyco_config.dart';
import 'lilyco_models.dart';
import 'lilyco_state.dart';

enum LilycoSheetTab { plans, wallet }

const _topUpTiersFen = <int>[100, 500, 1000, 2000, 5000, 10000];

Future<void> showLilycoPlansSheet(
  BuildContext context, {
  LilycoSheetTab initialTab = LilycoSheetTab.plans,
}) async {
  await showNestedSheet<void>(
    context,
    builder: (_) => LilycoPlansSheet(initialTab: initialTab),
  );
}

class LilycoPlansSheet extends ConsumerStatefulWidget {
  const LilycoPlansSheet({super.key, this.initialTab = LilycoSheetTab.plans});

  final LilycoSheetTab initialTab;

  @override
  ConsumerState<LilycoPlansSheet> createState() => _LilycoPlansSheetState();
}

class _LilycoPlansSheetState extends ConsumerState<LilycoPlansSheet> {
  final _couponController = TextEditingController();
  late LilycoSheetTab _tab = widget.initialTab;
  int _selectedTopUpFen = 2000;
  List<LilycoPlan> _plans = const [];
  LilycoWalletBalance? _wallet;
  LilycoPlan? _selected;
  LilycoPriceQuote? _quote;
  LilycoWechatOrder? _pendingWechat;
  LilycoAlipayOrder? _pendingAlipay;
  bool _pendingForTopUp = false;
  String _appliedCoupon = '';
  String _purchaseRef = '';
  bool _loading = true;
  bool _busy = false;
  String? _error;
  String? _notice;
  Timer? _pollTimer;
  int _pollAttempts = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_loadData());
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _couponController.dispose();
    super.dispose();
  }

  String get _token => ref.read(lilycoControllerProvider).sessionToken;
  LilycoApi get _api => ref.read(lilycoApiProvider);
  bool get _hasPendingOrder =>
      _pendingWechat != null || _pendingAlipay != null;

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final plans = await _api.fetchPlans();
      LilycoWalletBalance? wallet;
      if (_token.isNotEmpty) {
        try {
          wallet = await _api.fetchWalletBalance(_token);
        } catch (_) {
          wallet = null;
        }
      }
      if (!mounted) return;
      final initial = plans.isEmpty
          ? null
          : plans.firstWhere((p) => p.featured, orElse: () => plans.first);
      final hasActive =
          ref.read(lilycoControllerProvider).profile?.hasActivePlan == true;
      setState(() {
        _plans = plans;
        _wallet = wallet;
        _selected = initial;
        _loading = false;
      });
      if (initial != null) {
        if (!hasActive && _appliedCoupon.isEmpty && _token.isNotEmpty) {
          await _tryAutoWelcomeCoupon(initial);
        } else {
          await _refreshQuote(initial, _appliedCoupon);
        }
      }
    } on LilycoApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '加载套餐失败，请稍后重试';
      });
    }
  }

  Future<void> _tryAutoWelcomeCoupon(LilycoPlan plan) async {
    try {
      final quote = await _api.quotePlan(
        sessionToken: _token,
        planCode: plan.code,
        coupon: LilycoConfig.defaultCouponCode,
      );
      if (!mounted || _selected?.code != plan.code) return;
      final applied = quote.points < plan.basePoints;
      if (applied) {
        _couponController.text = LilycoConfig.defaultCouponCode;
      }
      setState(() {
        _quote = quote;
        _appliedCoupon = applied ? LilycoConfig.defaultCouponCode : '';
        _notice = applied ? LilycoCopy.of(context).autoWelcomeApplied : null;
      });
    } catch (_) {
      await _refreshQuote(plan, '');
    }
  }

  Future<void> _refreshQuote(LilycoPlan plan, String coupon) async {
    _pollTimer?.cancel();
    setState(() {
      _selected = plan;
      _pendingWechat = null;
      _pendingAlipay = null;
      _pendingForTopUp = false;
      _purchaseRef = '';
      _notice = null;
      _error = null;
      _quote = LilycoPriceQuote(
        amountFen: (plan.priceCny * 100).round(),
        points: plan.basePoints,
      );
    });
    if (_token.isEmpty) return;
    try {
      final quote = await _api.quotePlan(
        sessionToken: _token,
        planCode: plan.code,
        coupon: coupon,
      );
      if (!mounted || _selected?.code != plan.code) return;
      setState(() {
        _quote = quote;
        _appliedCoupon = coupon.trim().toUpperCase();
      });
    } on LilycoApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    }
  }

  Future<void> _applyCoupon(String code) async {
    final clean = code.trim().toUpperCase();
    _couponController.text = clean;
    final plan = _selected;
    if (plan != null) {
      await _refreshQuote(plan, clean);
    }
  }

  void _applyWelcomeCoupon() {
    unawaited(_applyCoupon(LilycoConfig.defaultCouponCode));
  }

  String _nextReference(String prefix) {
    final rand = Random.secure();
    final buf = StringBuffer(prefix);
    for (var i = 0; i < 16; i++) {
      buf.write(rand.nextInt(16).toRadixString(16));
    }
    return buf.toString();
  }

  void _clearPendingOrder() {
    _pollTimer?.cancel();
    setState(() {
      _pendingWechat = null;
      _pendingAlipay = null;
      _pendingForTopUp = false;
      _notice = null;
      _error = null;
    });
  }

  Future<void> _completePurchase() async {
    final plan = _selected;
    final quote = _quote;
    if (plan == null || quote == null || _token.isEmpty) return;
    if (_purchaseRef.isEmpty) _purchaseRef = _nextReference('link_');
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _api.purchasePlan(
        sessionToken: _token,
        planCode: plan.code,
        coupon: _appliedCoupon,
        reference: _purchaseRef,
        maxPoints: quote.points,
      );
      _pollTimer?.cancel();
      await ref
          .read(lilycoControllerProvider.notifier)
          .syncSubscription(activate: true);
      if (!mounted) return;
      Navigator.of(context).maybePop();
    } on LilycoApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = '开通套餐失败，请稍后重试';
      });
    }
  }

  Future<void> _finishTopUp() async {
    _pollTimer?.cancel();
    final successMsg = LilycoCopy.of(context).topUpSuccessNotice;
    try {
      final wallet = await _api.fetchWalletBalance(_token);
      if (!mounted) return;
      setState(() {
        _wallet = wallet;
        _pendingWechat = null;
        _pendingAlipay = null;
        _pendingForTopUp = false;
        _busy = false;
        _error = null;
        _notice = successMsg;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _pendingWechat = null;
        _pendingAlipay = null;
        _pendingForTopUp = false;
        _busy = false;
        _notice = successMsg;
      });
    }
  }

  Future<void> _startWechatInApp({
    required int amountFen,
    required String label,
    required bool forTopUp,
  }) async {
    if (_token.isEmpty) return;
    final copy = LilycoCopy.of(context);
    final waitMsg = forTopUp
        ? copy.waitingWechatTopUp
        : copy.waitingWechatPayment;
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      final order = await _api.createWechatExactOrder(
        sessionToken: _token,
        amountFen: amountFen,
        reference: _nextReference('wx_'),
        planName: label,
      );
      if (!mounted) return;
      setState(() {
        _pendingWechat = order;
        _pendingAlipay = null;
        _pendingForTopUp = forTopUp;
        _busy = false;
        _notice = waitMsg;
      });
      _startPolling();
    } on LilycoApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
      });
    }
  }

  Future<void> _openAlipayCheckout(String paymentUrl) async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      final appUri = Uri.parse(
        'alipays://platformapi/startapp?appId=20000067'
        '&url=${Uri.encodeComponent(paymentUrl)}',
      );
      try {
        final opened = await launchUrl(
          appUri,
          mode: LaunchMode.externalApplication,
        );
        if (opened) return;
      } catch (_) {
        // Fallback to browser checkout when Alipay app is unavailable.
      }
    }
    unawaited(dialogs.openUrl(paymentUrl));
  }

  Future<void> _startAlipayDirect({
    required int amountFen,
    required String label,
    required bool forTopUp,
  }) async {
    if (_token.isEmpty) return;
    final waitingMsg = LilycoCopy.of(context).waitingPayment;
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      final order = await _api.createAlipayExactOrder(
        sessionToken: _token,
        amountFen: amountFen,
        reference: _nextReference('ali_'),
        planName: label,
      );
      if (!mounted) return;
      setState(() {
        _pendingAlipay = order;
        _pendingWechat = null;
        _pendingForTopUp = forTopUp;
        _busy = false;
        _notice = waitingMsg;
      });
      unawaited(_openAlipayCheckout(order.paymentUrl));
      _startPolling();
    } on LilycoApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
      });
    }
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollAttempts = 0;
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted || !_hasPendingOrder || ++_pollAttempts > 120) {
        _pollTimer?.cancel();
        return;
      }
      unawaited(_checkPendingOrder(manual: false));
    });
  }

  Future<void> _checkPendingOrder({required bool manual}) async {
    final wechat = _pendingWechat;
    final alipay = _pendingAlipay;
    if ((wechat == null && alipay == null) || _busy) return;
    if (manual) setState(() => _busy = true);
    try {
      final status = wechat != null
          ? await _api.checkWechatOrder(
              sessionToken: _token,
              orderNo: wechat.orderNo,
            )
          : await _api.checkAlipayOrder(
              sessionToken: _token,
              orderNo: alipay!.orderNo,
            );
      if (!mounted) return;
      if (status == 'paid') {
        _pollTimer?.cancel();
        if (_pendingForTopUp) {
          await _finishTopUp();
        } else {
          await _completePurchase();
        }
        return;
      }
      if (manual) {
        setState(() {
          _busy = false;
          _notice = '尚未收到付款确认，请稍等几秒后重试，切勿重复付款。';
        });
      }
    } on LilycoApiException catch (e) {
      if (!mounted) return;
      if (manual) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy = LilycoCopy.of(context);
    final colors = context.colorScheme;
    return Surface(
      color: SurfaceLevel.page.colorOf(colors),
      child: SafeArea(
        child: Column(
          children: [
            _buildHeader(context, copy),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: SegmentedControl<LilycoSheetTab>(
                segments: [
                  (LilycoSheetTab.plans, copy.plansTabLabel),
                  (LilycoSheetTab.wallet, copy.walletTabLabel),
                ],
                value: _tab,
                onChanged: (next) {
                  if (next == _tab) return;
                  _clearPendingOrder();
                  setState(() => _tab = next);
                },
              ),
            ),
            Expanded(
              child: _tab == LilycoSheetTab.plans
                  ? _buildPlansBody(context, copy)
                  : _buildWalletBody(context, copy),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, LilycoCopy copy) {
    final colors = context.colorScheme;
    final paid = _wallet?.paidBalance;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(
                  copy.plansSheetTitle,
                  style: AppTextStyle.title3.of(context, emphasized: true),
                ),
                if (paid != null)
                  Text(
                    '${copy.walletBalanceLabel}: $paid 积分',
                    style: AppTextStyle.caption1
                        .of(context)
                        .copyWith(color: colors.onSurfaceVariant),
                  ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const GlyphIcon(AppGlyphs.close, size: 20),
          ),
        ],
      ),
    );
  }

  Widget _buildPlansBody(BuildContext context, LilycoCopy copy) {
    if (_loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [const ActivityIndicator(), Text(copy.loadingPlans)],
        ),
      );
    }
    if (_plans.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            Text(_error ?? copy.noPlansAvailable),
            FilledButton(onPressed: _loadData, child: Text(copy.retryLabel)),
          ],
        ),
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          if (_pendingWechat != null && !_pendingForTopUp)
            _buildWechatQrCard(context, copy, _pendingWechat!)
          else ...[
            _buildCouponBar(context, copy),
            for (final plan in _plans) _buildPlanTile(context, copy, plan),
          ],
          if (_error != null) _buildMessage(context, _error!, isError: true),
          if (_notice != null) _buildMessage(context, _notice!, isError: false),
          if (_selected != null && _quote != null)
            _buildCheckoutFooter(context, copy, _selected!, _quote!),
        ],
      ),
    );
  }

  Widget _buildWalletBody(BuildContext context, LilycoCopy copy) {
    final colors = context.colorScheme;
    final selectedYuan = (_selectedTopUpFen / 100.0).toStringAsFixed(0);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Text(
            copy.walletTopUpDesc,
            style: AppTextStyle.footnote
                .of(context)
                .copyWith(color: colors.onSurfaceVariant),
          ),
          if (_pendingWechat != null && _pendingForTopUp)
            _buildWechatQrCard(context, copy, _pendingWechat!)
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final fen in _topUpTiersFen)
                  _buildTopUpChip(context, fen),
              ],
            ),
          if (_error != null) _buildMessage(context, _error!, isError: true),
          if (_notice != null) _buildMessage(context, _notice!, isError: false),
          if (_hasPendingOrder && _pendingForTopUp) ...[
            FilledButton(
              onPressed: _busy
                  ? null
                  : () => unawaited(_checkPendingOrder(manual: true)),
              child: Text(copy.checkTopUp),
            ),
            if (_pendingAlipay != null)
              OutlinedButton(
                onPressed: () =>
                    unawaited(_openAlipayCheckout(_pendingAlipay!.paymentUrl)),
                child: Text(copy.reopenAlipay),
              ),
            TextButton(
              onPressed: _busy ? null : _clearPendingOrder,
              child: Text(copy.changePayMethod),
            ),
          ] else ...[
            FilledButton(
              onPressed: _busy
                  ? null
                  : () => unawaited(
                      _startWechatInApp(
                        amountFen: _selectedTopUpFen,
                        label: '钱包快充',
                        forTopUp: true,
                      ),
                    ),
              child: Text('${copy.topUpWithWechat} ¥$selectedYuan'),
            ),
            OutlinedButton(
              onPressed: _busy
                  ? null
                  : () => unawaited(
                      _startAlipayDirect(
                        amountFen: _selectedTopUpFen,
                        label: '钱包快充',
                        forTopUp: true,
                      ),
                    ),
              child: Text('${copy.payWithAlipay} ¥$selectedYuan'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTopUpChip(BuildContext context, int fen) {
    final colors = context.colorScheme;
    final selected = _selectedTopUpFen == fen;
    final yuan = fen ~/ 100;
    final pts = yuan * 10;
    return PressSurface(
      fill: selected
          ? colors.primaryContainer.withValues(alpha: 0.5)
          : colors.surfaceContainerLow,
      shape: AppShape.lg.copyWith(
        side: BorderSide(
          color: selected ? colors.primary : colors.outlineVariant,
          width: selected ? 1.8 : 1.0,
        ),
      ),
      onPressed: _busy ? null : () => setState(() => _selectedTopUpFen = fen),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 2,
          children: [
            Text(
              '¥$yuan',
              style: AppTextStyle.subheadline
                  .of(context, emphasized: true)
                  .copyWith(color: colors.primary),
            ),
            Text(
              '$pts 积分',
              style: AppTextStyle.caption1
                  .of(context)
                  .copyWith(color: colors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWechatQrCard(
    BuildContext context,
    LilycoCopy copy,
    LilycoWechatOrder order,
  ) {
    final colors = context.colorScheme;
    final yuan = (order.amountFen / 100.0).toStringAsFixed(2);
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colors.surfaceContainerLow,
        shape: AppShape.xl.copyWith(
          side: BorderSide(color: colors.primary.withValues(alpha: 0.4)),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          spacing: 12,
          children: [
            Text(
              '微信扫一扫 · ¥$yuan（到账 ${order.pointsCredit} 积分）',
              textAlign: TextAlign.center,
              style: AppTextStyle.subheadline.of(context, emphasized: true),
            ),
            QrCodeView(data: order.codeUrl, size: 220),
            Text(
              '订单号：${order.orderNo}',
              style: AppTextStyle.caption1
                  .of(context)
                  .copyWith(color: colors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCouponBar(BuildContext context, LilycoCopy copy) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: TextFormField(
                controller: _couponController,
                decoration: InputDecoration(hintText: copy.couponHint),
              ),
            ),
            OutlinedButton(
              onPressed: _busy
                  ? null
                  : () => unawaited(_applyCoupon(_couponController.text)),
              child: Text(copy.applyCoupon),
            ),
          ],
        ),
        if (_appliedCoupon != LilycoConfig.defaultCouponCode)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: _busy ? null : _applyWelcomeCoupon,
              child: Text(copy.applyWelcome20),
            ),
          ),
      ],
    );
  }

  Widget _buildPlanTile(
    BuildContext context,
    LilycoCopy copy,
    LilycoPlan plan,
  ) {
    final colors = context.colorScheme;
    final isSelected = _selected?.code == plan.code;
    final priceText = plan.priceCny == plan.priceCny.roundToDouble()
        ? '¥${plan.priceCny.toInt()}'
        : '¥${plan.priceCny.toStringAsFixed(1)}';
    return PressSurface(
      fill: isSelected
          ? colors.primaryContainer.withValues(alpha: 0.45)
          : colors.surfaceContainerLow,
      shape: AppShape.xl.copyWith(
        side: BorderSide(
          color: isSelected ? colors.primary : colors.outlineVariant,
          width: isSelected ? 1.8 : 1.0,
        ),
      ),
      onPressed: _busy
          ? null
          : () => unawaited(_refreshQuote(plan, _appliedCoupon)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    plan.name,
                    style: AppTextStyle.subheadline.of(
                      context,
                      emphasized: true,
                    ),
                  ),
                ),
                Text(
                  '$priceText / ${plan.durationDays}天',
                  style: AppTextStyle.subheadline
                      .of(context, emphasized: true)
                      .copyWith(color: colors.primary),
                ),
              ],
            ),
            Text(
              '${plan.trafficGb} GB · ${plan.speedLimitMbps} Mbps'
              '${plan.featured ? ' · ${copy.featuredTag}' : ''}',
              style: AppTextStyle.caption1
                  .of(context)
                  .copyWith(color: colors.onSurfaceVariant),
            ),
            if (plan.tagline.isNotEmpty)
              Text(
                plan.tagline,
                style: AppTextStyle.caption1
                    .of(context)
                    .copyWith(color: colors.onSurfaceVariant),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCheckoutFooter(
    BuildContext context,
    LilycoCopy copy,
    LilycoPlan plan,
    LilycoPriceQuote quote,
  ) {
    final paid = _wallet?.paidBalance ?? 0;
    final enoughPoints = paid >= quote.points;
    final shortfallFen = max(100, (quote.points - paid) * 10);
    final payYuan = (shortfallFen / 100.0).toStringAsFixed(2);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        if (_hasPendingOrder && !_pendingForTopUp) ...[
          FilledButton(
            onPressed: _busy
                ? null
                : () => unawaited(_checkPendingOrder(manual: true)),
            child: Text(copy.checkPayment),
          ),
          if (_pendingAlipay != null)
            OutlinedButton(
              onPressed: () =>
                  unawaited(_openAlipayCheckout(_pendingAlipay!.paymentUrl)),
              child: Text(copy.reopenAlipay),
            ),
          TextButton(
            onPressed: _busy ? null : _clearPendingOrder,
            child: Text(copy.changePayMethod),
          ),
        ] else if (enoughPoints)
          FilledButton(
            onPressed: _busy ? null : () => unawaited(_completePurchase()),
            child: Text('${copy.buyWithPoints}（${quote.points} 积分）'),
          )
        else ...[
          FilledButton(
            onPressed: _busy
                ? null
                : () => unawaited(
                    _startWechatInApp(
                      amountFen: shortfallFen,
                      label: plan.name,
                      forTopUp: false,
                    ),
                  ),
            child: Text('${copy.payWithWechatInApp} ¥$payYuan'),
          ),
          OutlinedButton(
            onPressed: _busy
                ? null
                : () => unawaited(
                    _startAlipayDirect(
                      amountFen: shortfallFen,
                      label: plan.name,
                      forTopUp: false,
                    ),
                  ),
            child: Text('${copy.payWithAlipay} ¥$payYuan'),
          ),
        ],
      ],
    );
  }

  Widget _buildMessage(
    BuildContext context,
    String text, {
    required bool isError,
  }) {
    final colors = context.colorScheme;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: isError ? colors.errorContainer : colors.primaryContainer,
        shape: AppShape.md,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Text(
          text,
          style: AppTextStyle.footnote
              .of(context)
              .copyWith(
                color: isError
                    ? colors.onErrorContainer
                    : colors.onPrimaryContainer,
              ),
        ),
      ),
    );
  }
}
