import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/dashboard/widgets/proxy_groups.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import 'lilyco_config.dart';
import 'lilyco_models.dart';
import 'lilyco_plans_sheet.dart';
import 'lilyco_state.dart';

const _connectedEmerald = Color(0xFF10B981);

class LilycoSimpleHome extends ConsumerWidget {
  const LilycoSimpleHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final copy = LilycoCopy.of(context);
    final colors = context.colorScheme;
    final state = ref.watch(lilycoControllerProvider);
    final isStart = ref.watch(isStartProvider);
    final runTime = ref.watch(runTimeProvider);
    final groups = ref.watch(visibleGroupsStateProvider).value;
    final primaryGroup = groups.isNotEmpty ? groups.first : null;
    final selectedNode = primaryGroup == null
        ? null
        : ref.watch(selectedProxyNameProvider(primaryGroup.name));

    return Surface(
      color: SurfaceLevel.page.colorOf(colors),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 16,
                children: [
                  _TopBar(
                    copy: copy,
                    username: state.profile?.username ?? '',
                    syncing: state.syncing,
                    onRefresh: () {
                      unawaited(
                        ref
                            .read(lilycoControllerProvider.notifier)
                            .syncSubscription(activate: true),
                      );
                    },
                    onProMode: () {
                      unawaited(
                        ref
                            .read(lilycoControllerProvider.notifier)
                            .setSimpleMode(false),
                      );
                    },
                    onLogout: () {
                      unawaited(
                        ref.read(lilycoControllerProvider.notifier).logout(),
                      );
                    },
                  ),
                  _ConnectHero(
                    copy: copy,
                    isStart: isStart,
                    busy: state.syncing || state.busy,
                    runTime: runTime,
                    onToggle: () {
                      unawaited(
                        ref
                            .read(lilycoControllerProvider.notifier)
                            .toggleConnect(),
                      );
                    },
                  ),
                  if (state.error != null && state.error!.isNotEmpty)
                    _FeedbackBanner(message: state.error!, isError: true),
                  if (state.notice != null && state.notice!.isNotEmpty)
                    _FeedbackBanner(message: state.notice!, isError: false),
                  _RouteCard(
                    copy: copy,
                    groupName: primaryGroup?.name,
                    selectedNode: selectedNode,
                    onOpenNodes: () {
                      unawaited(
                        showProxiesSheet(
                          context,
                          groupName: primaryGroup?.name,
                        ),
                      );
                    },
                  ),
                  _PlanCard(
                    copy: copy,
                    profile: state.profile,
                    syncing: state.syncing,
                    onRefresh: () {
                      unawaited(
                        ref
                            .read(lilycoControllerProvider.notifier)
                            .syncSubscription(activate: true),
                      );
                    },
                  ),
                  Text(
                    copy.complianceNotice,
                    textAlign: TextAlign.center,
                    style: AppTextStyle.caption1
                        .of(context)
                        .copyWith(color: colors.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.copy,
    required this.username,
    required this.syncing,
    required this.onRefresh,
    required this.onProMode,
    required this.onLogout,
  });

  final LilycoCopy copy;
  final String username;
  final bool syncing;
  final VoidCallback onRefresh;
  final VoidCallback onProMode;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(
                copy.brandTitle,
                style: AppTextStyle.title3.of(context, emphasized: true),
              ),
              if (username.isNotEmpty)
                Text(
                  username,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.caption1
                      .of(context)
                      .copyWith(color: colors.onSurfaceVariant),
                ),
            ],
          ),
        ),
        IconButton(
          tooltip: copy.refreshSub,
          onPressed: syncing ? null : onRefresh,
          icon: syncing
              ? const SizedBox.square(dimension: 18, child: ActivityIndicator())
              : const GlyphIcon(AppGlyphs.refresh, size: 20),
        ),
        OutlinedButton(onPressed: onProMode, child: Text(copy.enterProMode)),
        IconButton(
          tooltip: copy.logout,
          onPressed: onLogout,
          icon: const GlyphIcon(AppGlyphs.close, size: 20),
        ),
      ],
    );
  }
}

class _ConnectHero extends StatelessWidget {
  const _ConnectHero({
    required this.copy,
    required this.isStart,
    required this.busy,
    required this.runTime,
    required this.onToggle,
  });

  final LilycoCopy copy;
  final bool isStart;
  final bool busy;
  final int? runTime;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final buttonColor = isStart ? _connectedEmerald : colors.primary;
    final label = busy
        ? copy.connecting
        : isStart
        ? copy.connected
        : copy.disconnected;

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colors.surfaceContainerLow,
        shape: AppShape.xl.copyWith(
          side: BorderSide(color: colors.outlineVariant),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
        child: Column(
          spacing: 16,
          children: [
            ElasticPress(
              child: PressSurface(
                fill: buttonColor,
                shape: AppShape.circle,
                onPressed: busy ? null : onToggle,
                child: SizedBox.square(
                  dimension: 152,
                  child: Center(
                    child: busy
                        ? const SizedBox.square(
                            dimension: 36,
                            child: ActivityIndicator(),
                          )
                        : GlyphIcon(
                            AppGlyphs.power,
                            size: 52,
                            color: colors.onPrimary,
                          ),
                  ),
                ),
              ),
            ),
            Text(
              label,
              style: AppTextStyle.headline.of(context, emphasized: true),
            ),
            Text(
              isStart && runTime != null ? getTimeText(runTime) : copy.tapHint,
              textAlign: TextAlign.center,
              style: AppTextStyle.footnote
                  .of(context)
                  .copyWith(color: colors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _RouteCard extends StatelessWidget {
  const _RouteCard({
    required this.copy,
    required this.groupName,
    required this.selectedNode,
    required this.onOpenNodes,
  });

  final LilycoCopy copy;
  final String? groupName;
  final String? selectedNode;
  final VoidCallback onOpenNodes;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final routeValue = (selectedNode != null && selectedNode!.isNotEmpty)
        ? selectedNode!
        : copy.autoNode;

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colors.surfaceContainerLow,
        shape: AppShape.xl.copyWith(
          side: BorderSide(color: colors.outlineVariant),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          spacing: 12,
          children: [
            GlyphIcon(AppGlyphs.proxies, size: 22, color: colors.primary),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    groupName == null || groupName!.isEmpty
                        ? copy.currentRoute
                        : '${copy.currentRoute} · $groupName',
                    style: AppTextStyle.caption1
                        .of(context)
                        .copyWith(color: colors.onSurfaceVariant),
                  ),
                  Text(
                    routeValue,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.subheadline.of(
                      context,
                      emphasized: true,
                    ),
                  ),
                ],
              ),
            ),
            OutlinedButton(
              onPressed: onOpenNodes,
              child: Text(copy.switchNode),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.copy,
    required this.profile,
    required this.syncing,
    required this.onRefresh,
  });

  final LilycoCopy copy;
  final LilycoProfile? profile;
  final bool syncing;
  final VoidCallback onRefresh;

  Widget _buildActions(BuildContext context, bool hasPlan, bool needsRenew) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (!hasPlan || needsRenew)
          FilledButton(
            onPressed: () {
              unawaited(showLilycoPlansSheet(context));
            },
            child: Text(needsRenew ? copy.renewPlan : copy.activatePlan),
          )
        else
          OutlinedButton(
            onPressed: () {
              unawaited(showLilycoPlansSheet(context));
            },
            child: Text(copy.activatePlan),
          ),
        OutlinedButton(
          onPressed: () {
            unawaited(
              showLilycoPlansSheet(context, initialTab: LilycoSheetTab.wallet),
            );
          },
          child: Text(copy.walletTopUp),
        ),
        TextButton(
          onPressed: syncing ? null : onRefresh,
          child: Text(copy.refreshSub),
        ),
        TextButton(
          onPressed: () {
            unawaited(
              dialogs.showAlert(
                title: copy.guideDialogTitle,
                message: TextSpan(text: copy.guideDialogBody),
              ),
            );
          },
          child: Text(copy.setupGuide),
        ),
      ],
    );
  }

  Widget _buildHeader(
    BuildContext context, {
    required String planName,
    required Color badgeBg,
    required Color badgeFg,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          copy.planTitle,
          style: AppTextStyle.subheadline.of(context, emphasized: true),
        ),
        DecoratedBox(
          decoration: ShapeDecoration(color: badgeBg, shape: AppShape.full),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: Text(
              planName,
              style: AppTextStyle.caption1
                  .of(context, emphasized: true)
                  .copyWith(color: badgeFg),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final hasPlan = profile?.hasActivePlan == true;
    final isExpired = profile?.isExpired == true;
    final isQuotaExhausted = profile?.isQuotaExhausted == true;
    final isExpiringSoon = profile?.isExpiringSoon == true;
    final needsRenew = isExpired || isQuotaExhausted || isExpiringSoon;
    final planName = hasPlan && profile!.effectivePlanName.isNotEmpty
        ? profile!.effectivePlanName
        : isQuotaExhausted
        ? copy.planQuotaExhausted
        : isExpired
        ? copy.planExpired
        : copy.noPlan;
    final used = formatTrafficBytes(profile?.effectiveUsedBytes ?? 0);
    final remaining = formatTrafficBytes(profile?.effectiveRemainingBytes ?? 0);
    final total = formatTrafficBytes(profile?.effectiveTotalBytes ?? 0);
    final trafficText =
        '${copy.usedTraffic} $used · '
        '${copy.remainingTraffic} $remaining / $total';
    final expires = formatExpireDate(
      profile?.effectiveExpireAt ?? 0,
      zh: copy.zh,
    );
    final inactiveText = profile?.expiryWarning.isNotEmpty == true
        ? profile!.expiryWarning
        : isQuotaExhausted
        ? copy.quotaExhaustedGuide
        : isExpired
        ? copy.expiredGuide
        : copy.noPlanGuide;
    final borderColor = !hasPlan && (isExpired || isQuotaExhausted)
        ? colors.error
        : colors.outlineVariant;
    final badgeBg = !hasPlan
        ? colors.errorContainer
        : isExpiringSoon
        ? colors.tertiaryContainer
        : colors.primaryContainer;
    final badgeFg = !hasPlan
        ? colors.onErrorContainer
        : isExpiringSoon
        ? colors.onTertiaryContainer
        : colors.onPrimaryContainer;
    final daysLeft = profile?.daysRemaining ?? 0;
    final soonWarning = profile?.expiryWarning.isNotEmpty == true
        ? profile!.expiryWarning
        : '${copy.planExpiringSoon}（仅剩 $daysLeft 天），建议提前续费。';

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colors.surfaceContainerLow,
        shape: AppShape.xl.copyWith(side: BorderSide(color: borderColor)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            _buildHeader(
              context,
              planName: planName,
              badgeBg: badgeBg,
              badgeFg: badgeFg,
            ),
            if (hasPlan) ...[
              LinearProgressIndicator(value: profile!.usageRatio, minHeight: 6),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 12,
                runSpacing: 4,
                children: [
                  Text(
                    trafficText,
                    style: AppTextStyle.footnote
                        .of(context)
                        .copyWith(color: colors.onSurfaceVariant),
                  ),
                  Text(
                    '${copy.expiresLabel}: $expires',
                    style: AppTextStyle.footnote
                        .of(context)
                        .copyWith(color: colors.onSurfaceVariant),
                  ),
                ],
              ),
              if (isExpiringSoon)
                Text(
                  soonWarning,
                  style: AppTextStyle.footnote
                      .of(context, emphasized: true)
                      .copyWith(color: colors.error),
                ),
            ] else ...[
              Text(
                inactiveText,
                style: AppTextStyle.footnote
                    .of(context)
                    .copyWith(color: colors.error),
              ),
              Text(
                copy.promoBadge,
                style: AppTextStyle.caption1
                    .of(context, emphasized: true)
                    .copyWith(color: colors.primary),
              ),
            ],
            _buildActions(context, hasPlan, needsRenew),
          ],
        ),
      ),
    );
  }
}

class _FeedbackBanner extends StatelessWidget {
  const _FeedbackBanner({required this.message, required this.isError});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final bg = isError ? colors.errorContainer : colors.primaryContainer;
    final fg = isError ? colors.onErrorContainer : colors.onPrimaryContainer;
    return DecoratedBox(
      decoration: ShapeDecoration(color: bg, shape: AppShape.md),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          spacing: 8,
          children: [
            GlyphIcon(
              isError ? AppGlyphs.warning : AppGlyphs.checkCircle,
              size: 18,
              color: fg,
            ),
            Expanded(
              child: Text(
                message,
                style: AppTextStyle.footnote.of(context).copyWith(color: fg),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
