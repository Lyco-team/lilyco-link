import 'package:flutter/widgets.dart';

abstract final class LilycoConfig {
  static const String appDisplayName = 'Lilyco Link';
  static const String apiBaseUrl = 'https://lilyco42.top';
  static const String subBaseUrl = 'https://sub.lilyco42.top';
  static const String fallbackSubBaseUrl = 'https://lilyco42.top';
  static const String portalUrl = 'https://lilyco42.top/';
  static const String walletUrl = 'https://lilyco42.top/account/#/wallet';
  static const String plansUrl = 'https://lilyco42.top/#/vpn/plans';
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
      ? '当前账号暂无可用流量套餐，请先前往官网开通套餐或充值钱包，再点“更新订阅”。'
      : 'No active traffic plan yet. Activate a plan or top up, then tap Refresh.';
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
}
