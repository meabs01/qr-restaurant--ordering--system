/// QR token usage per locked-in spec. Three purposes:
/// - `payment`: shown by the customer to the waiter; consuming it moves the
///   order from `placed` to `payment_confirmed`.
/// - `dispatch`: shown by the customer to the admin on dispatch.
/// - `delivery`: shown by the dispatcher to the customer; customer scans it
///   to mark the order `delivered`.
enum QrTokenPurpose {
  payment,
  dispatch,
  delivery;

  String get value => switch (this) {
        QrTokenPurpose.payment => 'payment',
        QrTokenPurpose.dispatch => 'dispatch',
        QrTokenPurpose.delivery => 'delivery',
      };

  static QrTokenPurpose fromString(String? value) => switch (value) {
        'dispatch' => QrTokenPurpose.dispatch,
        'delivery' => QrTokenPurpose.delivery,
        _ => QrTokenPurpose.payment,
      };
}

class QrToken {
  const QrToken({
    required this.id,
    required this.orderId,
    required this.purpose,
    required this.token,
    required this.expiresAt,
    this.used = false,
    this.usedAt,
  });

  final String id;
  final String orderId;
  final QrTokenPurpose purpose;
  final String token;
  final DateTime expiresAt;
  final bool used;
  final DateTime? usedAt;

  factory QrToken.fromJson(Map<String, dynamic> json) {
    return QrToken(
      id: json['id'] as String,
      orderId: json['orderId'] as String,
      purpose: QrTokenPurpose.fromString(json['purpose'] as String?),
      token: json['token'] as String,
      expiresAt: DateTime.parse(json['expiresAt'] as String),
      used: json['used'] as bool? ?? false,
      usedAt: json['usedAt'] != null ? DateTime.parse(json['usedAt'] as String) : null,
    );
  }
}