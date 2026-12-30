import 'lilyco_config.dart';

class LilycoApiException implements Exception {
  const LilycoApiException({
    required this.message,
    this.code = 'E_UNKNOWN',
    this.statusCode,
  });

  final String code;
  final String message;
  final int? statusCode;

  @override
  String toString() => 'LilycoApiException($code, $statusCode): $message';
}

class LilycoAuthResult {
  const LilycoAuthResult({
    required this.sessionToken,
    required this.username,
    this.emailConfirmationRequired = false,
  });

  final String sessionToken;
  final String username;
  final bool emailConfirmationRequired;
}

class LilycoSubscriptionLine {
  const LilycoSubscriptionLine({
    required this.id,
    required this.main,
    required this.plan,
    required this.label,
    required this.paused,
    required this.enabled,
    required this.usedBytes,
    required this.totalBytes,
    required this.expiresAt,
    required this.path,
    this.orderSuffix,
  });

  factory LilycoSubscriptionLine.fromJson(Map<String, Object?> json) {
    return LilycoSubscriptionLine(
      id: _asInt(json['id']),
      main: json['main'] == true,
      plan: _asString(json['plan']),
      label: _asString(json['label']),
      paused: json['paused'] == true,
      enabled: json['enabled'] != false,
      usedBytes: _asInt(json['used']),
      totalBytes: _asInt(json['total']),
      expiresAt: _asInt(json['expires']),
      path: _asString(json['path']),
      orderSuffix: json['order_suffix']?.toString(),
    );
  }

  final int id;
  final bool main;
  final String plan;
  final String label;
  final bool paused;
  final bool enabled;
  final int usedBytes;
  final int totalBytes;
  final int expiresAt;
  final String path;
  final String? orderSuffix;

  int get remainingBytes => totalBytes > usedBytes ? totalBytes - usedBytes : 0;

  bool isExpiredAt(DateTime now) =>
      expiresAt > 0 && expiresAt * 1000 < now.millisecondsSinceEpoch;

  bool get isQuotaExhausted => totalBytes > 0 && usedBytes >= totalBytes;

  bool isActiveAt(DateTime now) =>
      enabled &&
      !paused &&
      totalBytes > 0 &&
      !isExpiredAt(now) &&
      !isQuotaExhausted;

  double get usageRatio =>
      totalBytes > 0 ? (usedBytes / totalBytes).clamp(0.0, 1.0) : 0.0;

  Map<String, Object?> toJson() => {
    'id': id,
    'main': main,
    'plan': plan,
    'label': label,
    'paused': paused,
    'enabled': enabled,
    'used': usedBytes,
    'total': totalBytes,
    'expires': expiresAt,
    'path': path,
    'order_suffix': orderSuffix,
  };
}

class LilycoProfile {
  const LilycoProfile({
    required this.username,
    required this.email,
    required this.planName,
    required this.usedBytes,
    required this.totalBytes,
    required this.expireAt,
    required this.subPath,
    this.lines = const [],
    this.expiryWarning = '',
  });

  factory LilycoProfile.fromApiJson(Map<String, Object?> rawJson) {
    final dataRaw = rawJson['data'];
    final json = rawJson['user'] is Map
        ? rawJson
        : dataRaw is Map<String, Object?>
        ? dataRaw
        : dataRaw is Map
        ? Map<String, Object?>.from(dataRaw)
        : rawJson;
    final userRaw = json['user'];
    final user = userRaw is Map<String, Object?>
        ? userRaw
        : userRaw is Map
        ? Map<String, Object?>.from(userRaw)
        : const <String, Object?>{};
    final linesRaw = json['subscriptions'];
    final parsedLines = <LilycoSubscriptionLine>[];
    if (linesRaw is List) {
      for (final item in linesRaw) {
        if (item is Map) {
          parsedLines.add(
            LilycoSubscriptionLine.fromJson(Map<String, Object?>.from(item)),
          );
        }
      }
    }
    final upload = _asInt(user['upload_bytes']);
    final download = _asInt(user['download_bytes']);
    final used = json.containsKey('used_bytes')
        ? _asInt(json['used_bytes'])
        : upload + download;
    return LilycoProfile(
      username: _asString(user['username']),
      email: _asString(user['email']),
      planName: _asString(user['plan_name']),
      usedBytes: used,
      totalBytes: _asInt(user['total_bytes']),
      expireAt: _asInt(user['expire_at']),
      subPath: _asString(json['sub_path']),
      lines: parsedLines,
      expiryWarning: _asString(json['expiry_warning']),
    );
  }

  final String username;
  final String email;
  final String planName;
  final int usedBytes;
  final int totalBytes;
  final int expireAt;
  final String subPath;
  final List<LilycoSubscriptionLine> lines;
  final String expiryWarning;

  List<LilycoSubscriptionLine> activeLinesAt(DateTime now) => [
    for (final line in lines)
      if (line.isActiveAt(now) && line.path.isNotEmpty) line,
  ];

  LilycoSubscriptionLine? bestLineAt(DateTime now) {
    final active = activeLinesAt(now);
    if (active.isNotEmpty) {
      // Prefer highest tier / newest active line with remaining quota
      active.sort((a, b) => b.remainingBytes.compareTo(a.remainingBytes));
      return active.first;
    }
    for (final line in lines) {
      if (line.path.isNotEmpty) return line;
    }
    return null;
  }

  LilycoSubscriptionLine? get bestLine => bestLineAt(DateTime.now());

  bool hasActivePlanAt(DateTime now) {
    if (lines.any((line) => line.isActiveAt(now))) {
      return true;
    }
    final notExpired =
        expireAt > 0 && expireAt * 1000 >= now.millisecondsSinceEpoch;
    final hasQuota = totalBytes > 0 && usedBytes < totalBytes;
    return totalBytes > 0 && notExpired && hasQuota;
  }

  bool get hasActivePlan => hasActivePlanAt(DateTime.now());

  bool isExpiredAt(DateTime now) {
    if (hasActivePlanAt(now)) return false;
    if (lines.any((l) => l.totalBytes > 0 && l.isExpiredAt(now))) return true;
    return totalBytes > 0 &&
        expireAt > 0 &&
        expireAt * 1000 < now.millisecondsSinceEpoch;
  }

  bool get isExpired => isExpiredAt(DateTime.now());

  bool isQuotaExhaustedAt(DateTime now) {
    if (hasActivePlanAt(now)) return false;
    if (lines.any((l) => !l.isExpiredAt(now) && l.isQuotaExhausted)) {
      return true;
    }
    return totalBytes > 0 && usedBytes >= totalBytes;
  }

  bool get isQuotaExhausted => isQuotaExhaustedAt(DateTime.now());

  int daysRemainingAt(DateTime now) {
    final exp = effectiveExpireAt;
    if (!hasActivePlanAt(now) || exp <= 0) return 0;
    final diffMs = exp * 1000 - now.millisecondsSinceEpoch;
    if (diffMs <= 0) return 0;
    return (diffMs / 86400000).ceil();
  }

  int get daysRemaining => daysRemainingAt(DateTime.now());

  bool get isExpiringSoon =>
      hasActivePlan && daysRemaining > 0 && daysRemaining <= 3;

  int get activeLineCount => activeLinesAt(DateTime.now()).length;

  String get effectivePlanName {
    final line = bestLine;
    if (line != null && line.plan.isNotEmpty && line.totalBytes > 0) {
      if (line.label.isNotEmpty) return '${line.plan} · ${line.label}';
      if (line.orderSuffix != null && line.orderSuffix!.isNotEmpty) {
        return '${line.plan} · #${line.orderSuffix}';
      }
      return line.plan;
    }
    return planName;
  }

  int get effectiveUsedBytes => bestLine?.usedBytes ?? usedBytes;

  int get effectiveTotalBytes => bestLine?.totalBytes ?? totalBytes;

  int get effectiveRemainingBytes {
    final total = effectiveTotalBytes;
    final used = effectiveUsedBytes;
    return total > used ? total - used : 0;
  }

  int get effectiveExpireAt => bestLine?.expiresAt ?? expireAt;

  double get usageRatio {
    final total = effectiveTotalBytes;
    return total > 0 ? (effectiveUsedBytes / total).clamp(0.0, 1.0) : 0.0;
  }

  String? resolveSubUrl({
    String baseUrl = LilycoConfig.subBaseUrl,
    DateTime? now,
  }) {
    final raw = bestLineAt(now ?? DateTime.now())?.path ?? subPath;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    if (trimmed.endsWith('token=') || trimmed.endsWith('token=null')) {
      return null;
    }
    final cleanBase = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    final cleanPath = trimmed.startsWith('/') ? trimmed : '/$trimmed';
    return '$cleanBase$cleanPath';
  }

  Map<String, Object?> toJson() => {
    'user': {
      'username': username,
      'email': email,
      'plan_name': planName,
      'total_bytes': totalBytes,
      'expire_at': expireAt,
    },
    'used_bytes': usedBytes,
    'sub_path': subPath,
    'expiry_warning': expiryWarning,
    'subscriptions': [for (final line in lines) line.toJson()],
  };
}

String formatTrafficBytes(int bytes) {
  if (bytes <= 0) return '0 B';
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var value = bytes.toDouble();
  var unitIndex = 0;
  while (value >= 1024 && unitIndex < units.length - 1) {
    value /= 1024;
    unitIndex++;
  }
  if (unitIndex == 0) {
    return '${value.toInt()} B';
  }
  // Keep 2 decimals for GB/TB values so partial usage (e.g. 219.92 GB vs 220 GB)
  // never rounds back up to look "unused".
  if (unitIndex >= 3) {
    final rounded = value.roundToDouble();
    if (value >= 100) {
      return (value - rounded).abs() < 0.005
          ? '${rounded.toInt()} ${units[unitIndex]}'
          : '${value.toStringAsFixed(2)} ${units[unitIndex]}';
    }
    final oneDecimal = (value * 10).roundToDouble() / 10;
    return (value - oneDecimal).abs() < 0.005
        ? '${value.toStringAsFixed(1)} ${units[unitIndex]}'
        : '${value.toStringAsFixed(2)} ${units[unitIndex]}';
  }
  final precision = value >= 100 ? 0 : 1;
  return '${value.toStringAsFixed(precision)} ${units[unitIndex]}';
}

String formatExpireDate(int epochSeconds, {required bool zh}) {
  if (epochSeconds <= 0) {
    return zh ? '未设置' : 'N/A';
  }
  final dt = DateTime.fromMillisecondsSinceEpoch(
    epochSeconds * 1000,
    isUtc: true,
  ).toLocal();
  final y = dt.year.toString().padLeft(4, '0');
  final m = dt.month.toString().padLeft(2, '0');
  final d = dt.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

class LilycoPlan {
  const LilycoPlan({
    required this.id,
    required this.code,
    required this.name,
    required this.tagline,
    required this.priceCny,
    required this.trafficGb,
    required this.durationDays,
    required this.speedLimitMbps,
    this.featured = false,
  });

  factory LilycoPlan.fromJson(Map<String, Object?> json) {
    return LilycoPlan(
      id: _asInt(json['id']),
      code: _asString(json['code']),
      name: _asString(json['name']),
      tagline: _asString(json['tagline']),
      priceCny: _asDouble(json['price_cny']),
      trafficGb: _asInt(json['traffic_gb']),
      durationDays: _asInt(json['duration_days']),
      speedLimitMbps: _asInt(json['speed_limit_mbps']),
      featured: json['featured'] == true || _asInt(json['featured']) != 0,
    );
  }

  final int id;
  final String code;
  final String name;
  final String tagline;
  final double priceCny;
  final int trafficGb;
  final int durationDays;
  final int speedLimitMbps;
  final bool featured;

  int get basePoints => (priceCny * 10).round();
}

class LilycoWalletBalance {
  const LilycoWalletBalance({
    required this.balance,
    required this.paidBalance,
    required this.bonusBalance,
  });

  factory LilycoWalletBalance.fromJson(Map<String, Object?> json) {
    return LilycoWalletBalance(
      balance: _asInt(json['balance']),
      paidBalance: _asInt(json['paid_balance']),
      bonusBalance: _asInt(json['bonus_balance']),
    );
  }

  final int balance;
  final int paidBalance;
  final int bonusBalance;
}

class LilycoPriceQuote {
  const LilycoPriceQuote({required this.amountFen, required this.points});

  factory LilycoPriceQuote.fromJson(Map<String, Object?> json) {
    return LilycoPriceQuote(
      amountFen: _asInt(json['amount_fen']),
      points: _asInt(json['points']),
    );
  }

  final int amountFen;
  final int points;

  double get priceCny => amountFen / 100.0;
}

class LilycoAlipayOrder {
  const LilycoAlipayOrder({
    required this.orderNo,
    required this.paymentUrl,
    required this.amountFen,
    required this.pointsCredit,
  });

  factory LilycoAlipayOrder.fromJson(Map<String, Object?> json) {
    return LilycoAlipayOrder(
      orderNo: _asString(json['order_no']),
      paymentUrl: _asString(json['payment_url']),
      amountFen: _asInt(json['amount_fen']),
      pointsCredit: _asInt(json['points_credit']),
    );
  }

  final String orderNo;
  final String paymentUrl;
  final int amountFen;
  final int pointsCredit;
}

class LilycoWechatOrder {
  const LilycoWechatOrder({
    required this.orderNo,
    required this.codeUrl,
    required this.amountFen,
    required this.pointsCredit,
  });

  factory LilycoWechatOrder.fromJson(Map<String, Object?> json) {
    return LilycoWechatOrder(
      orderNo: _asString(json['order_no']),
      codeUrl: _asString(json['code_url']),
      amountFen: _asInt(json['amount_fen']),
      pointsCredit: _asInt(json['points_credit']),
    );
  }

  final String orderNo;
  final String codeUrl;
  final int amountFen;
  final int pointsCredit;
}

int _asInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? 0;
  return 0;
}

double _asDouble(Object? value) {
  if (value is double) return value;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? 0.0;
  return 0.0;
}

String _asString(Object? value) => value == null ? '' : value.toString().trim();
