class SourceOAuthToken {
  const SourceOAuthToken({
    required this.accessToken,
    this.refreshToken,
    this.expiresAt,
    this.userId,
    this.extra = const {},
  });

  final String accessToken;
  final String? refreshToken;
  final DateTime? expiresAt;
  final String? userId;
  final Map<String, String> extra;

  bool get isExpired {
    if (expiresAt == null) return false;
    return DateTime.now().isAfter(expiresAt!);
  }

  bool get needsRefresh {
    if (refreshToken == null) return false;
    if (expiresAt == null) return false;
    // Refresh if less than 5 minutes until expiry
    return DateTime.now().isAfter(expiresAt!.subtract(const Duration(minutes: 5)));
  }

  SourceOAuthToken copyWith({
    String? accessToken,
    String? refreshToken,
    DateTime? expiresAt,
    String? userId,
    Map<String, String>? extra,
  }) {
    return SourceOAuthToken(
      accessToken: accessToken ?? this.accessToken,
      refreshToken: refreshToken ?? this.refreshToken,
      expiresAt: expiresAt ?? this.expiresAt,
      userId: userId ?? this.userId,
      extra: extra ?? this.extra,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'accessToken': accessToken,
      'refreshToken': refreshToken,
      'expiresAt': expiresAt?.toIso8601String(),
      'userId': userId,
      'extra': extra,
    };
  }

  factory SourceOAuthToken.fromJson(Map<String, dynamic> json) {
    return SourceOAuthToken(
      accessToken: json['accessToken'] as String,
      refreshToken: json['refreshToken'] as String?,
      expiresAt: json['expiresAt'] != null
          ? DateTime.tryParse(json['expiresAt'] as String)
          : null,
      userId: json['userId'] as String?,
      extra: (json['extra'] as Map<String, dynamic>?)?.cast<String, String>() ?? const {},
    );
  }
}
