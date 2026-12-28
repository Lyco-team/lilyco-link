import 'dart:async';
import 'dart:math';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import 'lilyco_api.dart';
import 'lilyco_config.dart';
import 'lilyco_models.dart';
import 'lilyco_state.dart';

Future<void> showLilycoPlansSheet(BuildContext context) async {
  await showNestedSheet<void>(
    context,
    builder: (_) => const LilycoPlansSheet(),
  );
}

class LilycoPlansSheet extends ConsumerStatefulWidget {
  const LilycoPlansSheet({super.key});

  @override
  ConsumerState<LilycoPlansSheet> createState() => _LilycoPlansSheetState();
}

class _LilycoPlansSheetState extends ConsumerState<LilycoPlansSheet> {
  final _couponController = TextEditingController();
  List<LilycoPlan> _plans = const [];
  LilycoWalletBalance? _wallet;
  LilycoPlan? _selected;
  LilycoPriceQuote? _quote;
  LilycoAlipayOrder? _pendingOrder;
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
      setState(() {
        _plans = plans;
        _wallet = wallet;
        _selected = initial;
        _loading = false;
      });
      if (initial != null) {
        await _refreshQuote(initial, _appliedCoupon);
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

  Future<void> _refreshQuote(LilycoPlan plan, String coupon) async {
    _pollTimer?.cancel();
    setState(() {
      _selected = plan;
      _pendingOrder = null;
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

  String _nextReference(String prefix) {
    final rand = Random.secure();
    final buf = StringBuffer(prefix);
    for (var i = 0; i < 16; i++) {
      buf.write(rand.nextInt(16).toRadixString(16));
    }
    return buf.toString();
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

  Future<void> _startAlipayDirect() async {
    final plan = _selected;
    final quote = _quote;
    if (plan == null || quote == null || _token.isEmpty) return;
    final waitingMsg = LilycoCopy.of(context).waitingPayment;
    final paid = _wallet?.paidBalance ?? 0;
    final shortfallPts = max(1, quote.points - paid);
    final payFen = max(100, shortfallPts * 10);
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      final order = await _api.createAlipayExactOrder(
        sessionToken: _token,
        amountFen: payFen,
        reference: _nextReference('ali_'),
        planName: plan.name,
      );
      if (!mounted) return;
      setState(() {
        _pendingOrder = order;
        _busy = false;
        _notice = waitingMsg;
      });
      unawaited(dialogs.openUrl(order.paymentUrl));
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
    _pollTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || _pendingOrder == null || ++_pollAttempts > 90) {
        _pollTimer?.cancel();
        return;
      }
      unawaited(_checkAlipay(manual: false));
    });
  }

  Future<void> _checkAlipay({required bool manual}) async {
    final order = _pendingOrder;
    if (order == null || _busy) return;
    if (manual) setState(() => _busy = true);
    try {
      final status = await _api.checkAlipayOrder(
        sessionToken: _token,
        orderNo: order.orderNo,
      );
      if (!mounted) return;
      if (status == 'paid') {
        _pollTimer?.cancel();
        await _completePurchase();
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
            Expanded(child: _buildBody(context, copy)),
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

  Widget _buildBody(BuildContext context, LilycoCopy copy) {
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
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          _buildCouponBar(context, copy),
          for (final plan in _plans) _buildPlanTile(context, copy, plan),
          if (_error != null) _buildMessage(context, _error!, isError: true),
          if (_notice != null) _buildMessage(context, _notice!, isError: false),
          if (_selected != null && _quote != null)
            _buildCheckoutFooter(context, copy, _selected!, _quote!),
        ],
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
                decoration: InputDecoration(
                  labelText: copy.couponLabel,
                  hintText: copy.couponHint,
                ),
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
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: _busy
                ? null
                : () => unawaited(_applyCoupon(LilycoConfig.defaultCouponCode)),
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
    final webUrl = _appliedCoupon.isNotEmpty
        ? '${LilycoConfig.plansUrl}?coupon=${Uri.encodeComponent(_appliedCoupon)}'
        : LilycoConfig.plansUrlWithCoupon;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        if (_pendingOrder != null) ...[
          FilledButton(
            onPressed: _busy
                ? null
                : () => unawaited(_checkAlipay(manual: true)),
            child: Text(copy.checkPayment),
          ),
          OutlinedButton(
            onPressed: () =>
                unawaited(dialogs.openUrl(_pendingOrder!.paymentUrl)),
            child: Text(copy.reopenAlipay),
          ),
        ] else if (enoughPoints)
          FilledButton(
            onPressed: _busy ? null : () => unawaited(_completePurchase()),
            child: Text('${copy.buyWithPoints}（${quote.points} 积分）'),
          )
        else ...[
          FilledButton(
            onPressed: _busy ? null : () => unawaited(_startAlipayDirect()),
            child: Text('${copy.payWithAlipay} ¥$payYuan'),
          ),
          OutlinedButton(
            onPressed: () => unawaited(dialogs.openUrl(webUrl)),
            child: Text(copy.openWebWechat),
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
