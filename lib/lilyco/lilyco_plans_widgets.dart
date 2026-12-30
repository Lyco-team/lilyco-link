import 'package:fl_clash/ui/qr_code.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import 'lilyco_config.dart';
import 'lilyco_models.dart';

class LilycoWechatQrCard extends StatelessWidget {
  const LilycoWechatQrCard({super.key, required this.order});

  final LilycoWechatOrder order;

  @override
  Widget build(BuildContext context) {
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
}

class LilycoPlanTile extends StatelessWidget {
  const LilycoPlanTile({
    super.key,
    required this.plan,
    required this.copy,
    required this.selected,
    required this.onTap,
  });

  final LilycoPlan plan;
  final LilycoCopy copy;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final priceText = plan.priceCny == plan.priceCny.roundToDouble()
        ? '¥${plan.priceCny.toInt()}'
        : '¥${plan.priceCny.toStringAsFixed(1)}';
    return PressSurface(
      fill: selected
          ? colors.primaryContainer.withValues(alpha: 0.45)
          : colors.surfaceContainerLow,
      shape: AppShape.xl.copyWith(
        side: BorderSide(
          color: selected ? colors.primary : colors.outlineVariant,
          width: selected ? 1.8 : 1.0,
        ),
      ),
      onPressed: onTap,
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
}

class LilycoTopUpChip extends StatelessWidget {
  const LilycoTopUpChip({
    super.key,
    required this.fen,
    required this.selected,
    required this.onTap,
  });

  final int fen;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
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
      onPressed: onTap,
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
}

class LilycoSheetBanner extends StatelessWidget {
  const LilycoSheetBanner({
    super.key,
    required this.text,
    required this.isError,
  });

  final String text;
  final bool isError;

  @override
  Widget build(BuildContext context) {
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

class LilycoBusyBar extends StatelessWidget {
  const LilycoBusyBar({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 10,
        children: [
          const ActivityIndicator(),
          Text(
            label,
            style: AppTextStyle.footnote
                .of(context)
                .copyWith(color: colors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
