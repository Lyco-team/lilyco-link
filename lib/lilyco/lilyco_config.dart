import 'package:flutter/widgets.dart';

abstract final class LilycoConfig {
  static const String appDisplayName = 'Lilyco Link';
  static const String apiBaseUrl = 'https://lilyco42.top';
  static const String subBaseUrl = 'https://sub.lilyco42.top';
  static const String fallbackSubBaseUrl = 'https://lilyco42.top';
  static const String portalUrl = 'https://lilyco42.top/';
  static const String walletUrl = 'https://lilyco42.top/account/#/wallet';
  static const String plansUrl = 'https://lilyco42.top/#/vpn/plans';
  static const String plansUrlWithCoupon =
      'https://lilyco42.top/#/vpn/plans?coupon=WELCOME20';
  static const String defaultCouponCode = 'WELCOME20';
  static const String setupUrl = 'https://lilyco42.top/setup/';

  static const String managedProfileLabel = 'Lilyco Link';

  static const String prefsTokenKey = 'lilyco_session_token';
  static const String prefsSimpleModeKey = 'lilyco_simple_mode';
  static const String prefsProfileIdKey = 'lilyco_profile_id';
  static const String prefsProfileCacheKey = 'lilyco_profile_cache';

  static const Duration requestTimeout = Duration(seconds: 15);
}

class LilycoCopy {
  const LilycoCopy({required this.zh});

  factory LilycoCopy.of(BuildContext context) {
    final code = Localizations.maybeLocaleOf(context)?.languageCode ?? 'zh';
    return LilycoCopy(zh: code.toLowerCase().startsWith('zh'));
  }

  final bool zh;

  String get brandTitle => LilycoConfig.appDisplayName;
  String get authSubtitle => zh
      ? '注册或登录 Lilyco 账号，自动同步专属线路，一键加速'
      : 'Sign in or create a Lilyco account to auto-sync nodes and connect.';
  String get loginTab => zh ? '登录' : 'Sign In';
  String get registerTab => zh ? '注册' : 'Register';
  String get accountLabel => zh ? '用户名或邮箱' : 'Username or email';
  String get usernameLabel => zh ? '用户名（3-32 位字母/数字）' : 'Username (3-32 chars)';
  String get emailLabel => zh ? '邮箱（可选，便于找回）' : 'Email (optional)';
  String get passwordLabel => zh ? '密码（至少 8 位）' : 'Password (min 8 chars)';
  String get loginAction => zh ? '登录并自动导入线路' : 'Sign In & Sync Nodes';
  String get registerAction => zh ? '注册并开始使用' : 'Create Account & Start';
  String get enterProMode => zh ? '进入专业模式' : 'Pro Mode';
  String get skipToProMode =>
      zh ? '跳过登录，进入专业模式（原版 FlClash）' : 'Skip to Pro Mode (Full FlClash)';
  String get simpleModePill => zh ? '极简模式' : 'Simple';
  String get officialPortal => zh ? '官网首页' : 'Portal';
  String get complianceNotice => zh
      ? '合规提示：本客户端仅供境外合规网络加速与跨境研发学习使用，请遵守所在地区法律法规。'
      : 'Notice: Intended for compliant cross-border research & acceleration. Follow local laws.';

  String get connected => zh ? '已保护 · 点击断开' : 'Connected · Tap to Stop';
  String get disconnected => zh ? '未连接 · 点击启动' : 'Disconnected · Tap to Start';
  String get connecting => zh ? '正在同步并连接…' : 'Syncing & connecting…';
  String get tapHint =>
      zh ? '已自动选择最优节点，一键即可开启加密代理' : 'Optimal route pre-configured. Tap once.';
  String get refreshSub => zh ? '更新订阅' : 'Refresh';
  String get logout => zh ? '退出登录' : 'Sign Out';
  String get currentRoute => zh ? '当前线路' : 'Active Route';
  String get switchNode => zh ? '切换节点' : 'Nodes';
  String get autoNode => zh ? '智能自动选择' : 'Auto Select';
  String get planTitle => zh ? '套餐与流量' : 'Plan & Traffic';
  String get noPlan => zh ? '未开通套餐' : 'No Active Plan';
  String get planExpired => zh ? '套餐已到期' : 'Plan Expired';
  String get planQuotaExhausted => zh ? '流量已用尽' : 'Quota Exhausted';
  String get planExpiringSoon => zh ? '即将到期' : 'Expiring Soon';
  String get noPlanGuide => zh
      ? '当前账号暂无可用流量套餐，点击下方“开通套餐”即可在应用内微信扫码一步开通，付款后秒自动同步线路。'
      : 'No active plan yet. Tap Plans to scan WeChat QR in-app and auto-sync.';
  String get expiredGuide => zh
      ? '您的套餐已到期，代理连接已限制使用。请先续费套餐，再点击“更新订阅”恢复加速。'
      : 'Your plan has expired and connections are paused. Renew first, then tap Refresh.';
  String get quotaExhaustedGuide => zh
      ? '当前套餐流量已用尽，代理连接已限制使用。请升级或续费套餐后点击“更新订阅”。'
      : 'Your traffic quota is exhausted. Upgrade or renew your plan, then tap Refresh.';
  String get activatePlan => zh ? '开通套餐' : 'Plans';
  String get renewPlan => zh ? '立即续费' : 'Renew Now';
  String get walletTopUp => zh ? '钱包充值' : 'Wallet';
  String get setupGuide => zh ? '使用引导' : 'Guide';
  String get usedTraffic => zh ? '已用' : 'Used';
  String get remainingTraffic => zh ? '剩余流量' : 'Remaining';
  String get expiresLabel => zh ? '到期时间' : 'Expires';
  String get syncedNotice => zh ? '订阅线路已同步最新配置' : 'Subscription synced';
  String get hidePassword => zh ? '隐藏密码' : 'Hide password';
  String get showPassword => zh ? '显示密码' : 'Show password';
  String get emptyAccountError =>
      zh ? '请输入用户名或邮箱' : 'Please enter username or email';
  String get emptyUsernameError => zh ? '请输入用户名' : 'Please enter a username';
  String get weakPasswordError =>
      zh ? '密码长度至少为 8 位' : 'Password must be at least 8 characters';
  String get promoBadge =>
      zh ? '¥14.9 起 · 新客 8 折码 WELCOME20' : 'From ¥14.9 · 20% OFF: WELCOME20';
  String get plansSheetTitle => zh ? '选购 AI 加速套餐' : 'Choose an AI Plan';
  String get loadingPlans => zh ? '正在加载最新套餐…' : 'Loading plans…';
  String get retryLabel => zh ? '重试' : 'Retry';
  String get couponLabel => zh ? '优惠码' : 'Promo code';
  String get couponHint => zh
      ? '输入优惠码（新客 8 折 WELCOME20 / 老客 BACK70）'
      : 'Enter code (WELCOME20 for 20% off)';
  String get applyWelcome20 =>
      zh ? '一键领 8 折 WELCOME20' : 'Apply 20% OFF (WELCOME20)';
  String get applyCoupon => zh ? '核验' : 'Apply';
  String get walletBalanceLabel => zh ? '钱包实付积分' : 'Paid Points';
  String get featuredTag => zh ? '主推爆款' : 'Popular';
  String get buyWithPoints => zh ? '用积分立即开通' : 'Activate with Points';
  String get payWithWechatInApp =>
      zh ? '微信应用内扫码直购' : 'WeChat QR In-App Pay';
  String get payWithAlipay => zh ? '支付宝极速直购' : 'Alipay Checkout';
  String get openWebWechat => zh ? '网页微信扫码直购' : 'WeChat QR (Web)';
  String get checkPayment =>
      zh ? '我已付款 · 核对并自动开通' : 'I Paid · Verify & Activate';
  String get checkTopUp => zh ? '我已付款 · 立即刷新余额' : 'I Paid · Refresh Balance';
  String get reopenAlipay => zh ? '重新打开支付宝收银台' : 'Open Alipay Checkout';
  String get changePayMethod => zh ? '更换支付方式' : 'Change Payment';
  String get waitingPayment => zh
      ? '正在等待支付宝付款确认（每 3 秒自动核对），付款后将自动开通套餐并同步线路…'
      : 'Waiting for Alipay confirmation (auto-checks every 3s)…';
  String get waitingWechatPayment => zh
      ? '请用微信扫上方二维码付款（无需跳出应用，每 3 秒自动核对），付款后自动开通并同步线路！'
      : 'Scan the WeChat QR above in-app (auto-checks every 3s) to activate!';
  String get waitingWechatTopUp => zh
      ? '请用微信扫上方二维码完成充值（每 3 秒自动核对），积分到账永不过期！'
      : 'Scan the WeChat QR above to top up points (auto-checks every 3s).';
  String get autoWelcomeApplied =>
      zh ? '已自动为您套用新客 8 折码 WELCOME20' : 'Auto-applied 20% OFF (WELCOME20)';
  String get plansTabLabel => zh ? '选购套餐' : 'Plans';
  String get walletTabLabel => zh ? '钱包快充' : 'Top Up';
  String get walletTopUpDesc => zh
      ? '选择档位直接在应用内微信扫码充值（1 元 = 10 积分，全站通用永不过期），无需跳转浏览器。'
      : 'Top up points in-app via WeChat QR (¥1 = 10 pts, never expires).';
  String get topUpWithWechat =>
      zh ? '微信应用内扫码充值' : 'Top Up with WeChat QR';
  String get topUpSuccessNotice =>
      zh ? '积分已到账，钱包余额已更新！' : 'Points credited and balance updated!';
  String get guideDialogTitle =>
      zh ? '3 步上手 Lilyco Link' : 'Quick Start Guide';
  String get guideDialogBody => zh
      ? '1. 点击首页「开通套餐」或「钱包充值」，直接在应用内微信扫码付款（免跳转浏览器）。\n'
            '2. 付款成功后 3 秒内自动开通套餐并同步最新节点。\n'
            '3. 回到首页点击中间大按钮即可一键加速，随时可在「切换节点」选择日/美/新线路。'
      : '1. Tap Plans or Wallet to pay via in-app WeChat QR without leaving the app.\n'
            '2. Your plan activates and syncs nodes automatically within 3 seconds.\n'
            '3. Tap the big power button on Home to connect immediately.';
  String get planActivatedNotice =>
      zh ? '套餐已开通并同步最新线路！' : 'Plan activated and subscription synced!';
  String get noPlansAvailable =>
      zh ? '暂无可用套餐，请稍后重试或前往官网查看。' : 'No plans available right now.';
}
