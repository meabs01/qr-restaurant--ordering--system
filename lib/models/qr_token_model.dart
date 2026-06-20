class QrToken {
  const QrToken({
    required this.id,
    required this.restaurantId,
    required this.token,
    required this.tableLabel,
    this.expiresAt,
    this.revokedAt,
  });

  final String id;
  final String restaurantId;
  final String token;
  final String tableLabel;
  final DateTime? expiresAt;
  final DateTime? revokedAt;

  factory QrToken.fromJson(Map<String, dynamic> json) {
    return QrToken(
      id: json['id'] as String,
      restaurantId: json['restaurant_id'] as String,
      token: json['token'] as String,
      tableLabel: json['table_label'] as String,
      expiresAt: json['expires_at'] != null ? DateTime.parse(json['expires_at'] as String) : null,
      revokedAt: json['revoked_at'] != null ? DateTime.parse(json['revoked_at'] as String) : null,
    );
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = {
      'restaurant_id': restaurantId,
      'token': token,
      'table_label': tableLabel,
      'expires_at': expiresAt?.toIso8601String(),
      'revoked_at': revokedAt?.toIso8601String(),
    };
    if (id.isNotEmpty) {
      data['id'] = id;
    }
    return data;
  }
}
