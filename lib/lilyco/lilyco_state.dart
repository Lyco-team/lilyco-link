import 'dart:async';
import 'dart:convert';

import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'lilyco_api.dart';
import 'lilyco_config.dart';
import 'lilyco_models.dart';

@immutable
class LilycoSessionState {
  const LilycoSessionState({
    this.initialized = false,
    this.simpleMode = true,
    this.sessionToken = '',
    this.profile,
    this.managedProfileId,
    this.busy = false,
    this.syncing = false,
    this.error,
    this.notice,
  });

  final bool initialized;
  final bool simpleMode;
  final String sessionToken;
  final LilycoProfile? profile;
  final int? managedProfileId;
  final bool busy;
  final bool syncing;
  final String? error;
  final String? notice;

  bool get isLoggedIn => sessionToken.isNotEmpty;

  LilycoSessionState copyWith({
    bool? initialized,
    bool? simpleMode,
    String? sessionToken,
    LilycoProfile? profile,
    bool clearProfile = false,
    int? managedProfileId,
    bool clearManagedProfileId = false,
    bool? busy,
    bool? syncing,
    String? error,
    bool clearError = false,
    String? notice,
    bool clearNotice = false,
  }) {
    return LilycoSessionState(
      initialized: initialized ?? this.initialized,
      simpleMode: simpleMode ?? this.simpleMode,
      sessionToken: sessionToken ?? this.sessionToken,
      profile: clearProfile ? null : (profile ?? this.profile),
      managedProfileId: clearManagedProfileId
          ? null
          : (managedProfileId ?? this.managedProfileId),
      busy: busy ?? this.busy,
      syncing: syncing ?? this.syncing,
      error: clearError ? null : (error ?? this.error),
      notice: clearNotice ? null : (notice ?? this.notice),
    );
  }
}

final lilycoApiProvider = Provider<LilycoApi>((_) => LilycoApi());

final lilycoControllerProvider =
    NotifierProvider<LilycoController, LilycoSessionState>(
      LilycoController.new,
    );

class LilycoController extends Notifier<LilycoSessionState> {
  bool _hydrating = false;

  LilycoApi get _api => ref.read(lilycoApiProvider);

  @override
  LilycoSessionState build() => const LilycoSessionState();

  Future<SharedPreferences?> _prefs() async {
    try {
      return await SharedPreferences.getInstance();
    } catch (_) {
      return null;
    }
  }

  Future<void> hydrate() async {
    if (state.initialized || _hydrating) return;
    _hydrating = true;
    try {
      final prefs = await _prefs();
      final token = prefs?.getString(LilycoConfig.prefsTokenKey) ?? '';
      final simpleMode =
          prefs?.getBool(LilycoConfig.prefsSimpleModeKey) ?? true;
      final managedId = prefs?.getInt(LilycoConfig.prefsProfileIdKey);
      final cachedRaw = prefs?.getString(LilycoConfig.prefsProfileCacheKey);
      LilycoProfile? cachedProfile;
      if (cachedRaw != null && cachedRaw.isNotEmpty) {
        try {
          final decoded = json.decode(cachedRaw);
          if (decoded is Map) {
            cachedProfile = LilycoProfile.fromApiJson(
              Map<String, Object?>.from(decoded),
            );
          }
        } catch (_) {
          cachedProfile = null;
        }
      }
      state = state.copyWith(
        initialized: true,
        simpleMode: simpleMode,
        sessionToken: token,
        profile: cachedProfile,
        managedProfileId: managedId,
      );
      if (token.isNotEmpty) {
        unawaited(syncSubscription(activate: false, silent: true));
      }
    } finally {
      _hydrating = false;
    }
  }

  Future<void> setSimpleMode(bool enabled) async {
    state = state.copyWith(simpleMode: enabled);
    final prefs = await _prefs();
    await prefs?.setBool(LilycoConfig.prefsSimpleModeKey, enabled);
  }

  void clearMessages() {
    if (state.error != null || state.notice != null) {
      state = state.copyWith(clearError: true, clearNotice: true);
    }
  }

  Future<bool> login({
    required String account,
    required String password,
  }) async {
    state = state.copyWith(busy: true, clearError: true, clearNotice: true);
    try {
      final result = await _api.login(account: account, password: password);
      await _persistSession(result.sessionToken);
      state = state.copyWith(sessionToken: result.sessionToken, busy: false);
      await syncSubscription(activate: true);
      return true;
    } on LilycoApiException catch (error) {
      state = state.copyWith(busy: false, error: error.message);
      return false;
    } catch (_) {
      state = state.copyWith(busy: false, error: '登录失败，请稍后重试');
      return false;
    }
  }

  Future<bool> register({
    required String username,
    required String email,
    required String password,
  }) async {
    state = state.copyWith(busy: true, clearError: true, clearNotice: true);
    try {
      final result = await _api.register(
        username: username,
        email: email,
        password: password,
      );
      await _persistSession(result.sessionToken);
      state = state.copyWith(sessionToken: result.sessionToken, busy: false);
      await syncSubscription(activate: true);
      return true;
    } on LilycoApiException catch (error) {
      state = state.copyWith(busy: false, error: error.message);
      return false;
    } catch (_) {
      state = state.copyWith(busy: false, error: '注册失败，请稍后重试');
      return false;
    }
  }

  Future<bool> syncSubscription({
    bool activate = true,
    bool silent = false,
  }) async {
    final token = state.sessionToken;
    if (token.isEmpty) return false;
    state = state.copyWith(
      syncing: true,
      clearError: !silent,
      clearNotice: !silent,
    );
    try {
      final profile = await _api.fetchProfile(token);
      await _persistProfile(profile);
      state = state.copyWith(profile: profile);
      if (!profile.hasActivePlan) {
        if (ref.read(isStartProvider)) {
          ref.read(commonActionProvider.notifier).toggleRunning();
        }
        final msg = _inactiveReason(profile);
        state = state.copyWith(syncing: false, error: silent ? null : msg);
        return false;
      }
      final primaryUrl = profile.resolveSubUrl(
        baseUrl: LilycoConfig.subBaseUrl,
      );
      if (primaryUrl == null || primaryUrl.isEmpty) {
        state = state.copyWith(syncing: false);
        return false;
      }
      final fallbackUrl = profile.resolveSubUrl(
        baseUrl: LilycoConfig.fallbackSubBaseUrl,
      );
      await _applyManagedProfile(
        primaryUrl: primaryUrl,
        fallbackUrl: fallbackUrl,
        activate: activate,
      );
      final String? expiringNotice;
      if (profile.isExpiringSoon) {
        expiringNotice = profile.expiryWarning.isNotEmpty
            ? profile.expiryWarning
            : '套餐将在 ${profile.daysRemaining} 天后到期，建议提前续费';
      } else {
        expiringNotice = silent ? null : '订阅线路已同步最新配置';
      }
      state = state.copyWith(syncing: false, notice: expiringNotice);
      return true;
    } on LilycoApiException catch (error) {
      if (error.statusCode == 401) {
        await logout();
        state = state.copyWith(error: '登录状态已失效，请重新登录');
        return false;
      }
      state = state.copyWith(
        syncing: false,
        error: silent ? null : error.message,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        syncing: false,
        error: silent ? null : '同步订阅失败，请检查网络或确认套餐状态',
      );
      return false;
    }
  }

  String _inactiveReason(LilycoProfile? profile) {
    if (profile == null) {
      return '当前账号暂无有效套餐，请先开通套餐或充值钱包';
    }
    if (profile.expiryWarning.isNotEmpty) {
      return profile.expiryWarning;
    }
    if (profile.isQuotaExhausted) {
      return '当前套餐流量已用尽，已限制连接，请升级或续费套餐';
    }
    if (profile.isExpired) {
      final date = formatExpireDate(profile.effectiveExpireAt, zh: true);
      return '您的套餐已于 $date 到期，已限制连接，请续费后再使用';
    }
    return '当前账号暂无有效套餐，请先开通套餐或充值钱包';
  }

  Future<void> toggleConnect() async {
    if (state.syncing || state.busy) return;
    final running = ref.read(isStartProvider);
    if (running) {
      ref.read(commonActionProvider.notifier).toggleRunning();
      return;
    }
    state = state.copyWith(clearError: true, clearNotice: true);
    // Hard expiry / quota guard: never allow connecting with a stale cached YAML
    // when the account's plan is expired or out of quota.
    if (state.profile == null || !state.profile!.hasActivePlan) {
      final synced = await syncSubscription(activate: true);
      if (!synced || state.profile?.hasActivePlan != true) {
        state = state.copyWith(error: _inactiveReason(state.profile));
        return;
      }
    }
    var currentId = ref.read(currentProfileIdProvider);
    var currentProfile = ref.read(profilesProvider).getProfile(currentId);
    if (currentProfile == null || !await (await currentProfile.file).exists()) {
      final synced = await syncSubscription(activate: true);
      if (!synced) {
        if (state.error == null && state.profile?.hasActivePlan != true) {
          state = state.copyWith(error: _inactiveReason(state.profile));
        }
        return;
      }
      currentId = ref.read(currentProfileIdProvider);
      currentProfile = ref.read(profilesProvider).getProfile(currentId);
    }
    if (currentProfile == null) {
      state = state.copyWith(error: '未找到可用线路，请点击“更新订阅”重试');
      return;
    }
    ref.read(commonActionProvider.notifier).toggleRunning();
  }

  Future<void> logout() async {
    if (ref.read(isStartProvider)) {
      ref.read(commonActionProvider.notifier).toggleRunning();
    }
    final prefs = await _prefs();
    await prefs?.remove(LilycoConfig.prefsTokenKey);
    await prefs?.remove(LilycoConfig.prefsProfileCacheKey);
    state = state.copyWith(
      sessionToken: '',
      clearProfile: true,
      busy: false,
      syncing: false,
      clearError: true,
      clearNotice: true,
    );
  }

  Future<void> _applyManagedProfile({
    required String primaryUrl,
    required String? fallbackUrl,
    required bool activate,
  }) async {
    final profiles = ref.read(profilesProvider);
    final existing = _findManagedProfile(profiles, primaryUrl, fallbackUrl);
    final target =
        (existing ??
                Profile.normal(
                  label: LilycoConfig.managedProfileLabel,
                  url: primaryUrl,
                ))
            .copyWith(label: LilycoConfig.managedProfileLabel, url: primaryUrl);
    if (activate || ref.read(currentProfileIdProvider) == null) {
      ref.read(currentProfileIdProvider.notifier).value = target.id;
    }
    final actions = ref.read(profilesActionProvider.notifier);
    try {
      await actions.saveProfile(target);
    } catch (_) {
      if (fallbackUrl == null || fallbackUrl == primaryUrl) {
        rethrow;
      }
      final fallbackTarget = target.copyWith(url: fallbackUrl);
      await actions.saveProfile(fallbackTarget);
    }
    state = state.copyWith(managedProfileId: target.id);
    final prefs = await _prefs();
    await prefs?.setInt(LilycoConfig.prefsProfileIdKey, target.id);
  }

  Profile? _findManagedProfile(
    List<Profile> profiles,
    String primaryUrl,
    String? fallbackUrl,
  ) {
    final savedId = state.managedProfileId;
    if (savedId != null) {
      final byId = profiles.getProfile(savedId);
      if (byId != null) return byId;
    }
    for (final profile in profiles) {
      if (profile.label == LilycoConfig.managedProfileLabel ||
          profile.url == primaryUrl ||
          (fallbackUrl != null && profile.url == fallbackUrl)) {
        return profile;
      }
    }
    return null;
  }

  Future<void> _persistSession(String token) async {
    final prefs = await _prefs();
    await prefs?.setString(LilycoConfig.prefsTokenKey, token);
  }

  Future<void> _persistProfile(LilycoProfile profile) async {
    final prefs = await _prefs();
    await prefs?.setString(
      LilycoConfig.prefsProfileCacheKey,
      json.encode(profile.toJson()),
    );
  }
}
