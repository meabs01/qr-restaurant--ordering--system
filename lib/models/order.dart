import 'order_item.dart';

enum OrderStatus {
  pending,
  confirmed,
  preparing,
  ready,
  served,
  completed,
  cancelled;

  static OrderStatus fromString(String? val) {
    return OrderStatus.values.firstWhere(
      (e) => e.name == val,
      orElse: () => OrderStatus.pending,
    );
  }

  String get label {
    switch (this) {
      case OrderStatus.pending:
        return 'Pending';
      case OrderStatus.confirmed:
        return 'Confirmed';
      case OrderStatus.preparing:
        return 'Preparing';
      case OrderStatus.ready:
        return 'Ready';
      case OrderStatus.served:
        return 'Served';
      case OrderStatus.completed:
        return 'Completed';
      case OrderStatus.cancelled:
        return 'Cancelled';
    }
  }
}

class Order {
  const Order({
    required this.id,
    required this.restaurantId,
    this.customerId,
    this.qrTokenId,
    this.tableLabel,
    required this.status,
    required this.subtotal,
    required this.tax,
    required this.serviceCharge,
    required this.total,
    required this.currency,
    this.notes,
    required this.placedAt,
    this.completedAt,
    required this.paymentStatus,
    this.paymentReference,
    this.paymentMethod,
    this.items = const [],
  });

  final String id;
  final String restaurantId;
  final String? customerId;
  final String? qrTokenId;
  final String? tableLabel;
  final OrderStatus status;
  final double subtotal;
  final double tax;
  final double serviceCharge;
  final double total;
  final String currency;
  final String? notes;
  final DateTime placedAt;
  final DateTime? completedAt;
  final String paymentStatus; // 'pending', 'paid', 'failed'
  final String? paymentReference;
  final String? paymentMethod;
  final List<OrderItem> items;

  factory Order.fromJson(Map<String, dynamic> json, [List<OrderItem> items = const []]) {
    return Order(
      id: json['id'] as String,
      restaurantId: json['restaurant_id'] as String,
      customerId: json['customer_id'] as String?,
      qrTokenId: json['qr_token_id'] as String?,
      tableLabel: json['table_label'] as String?,
      status: OrderStatus.fromString(json['status'] as String?),
      subtotal: (json['subtotal'] as num).toDouble(),
      tax: (json['tax'] as num).toDouble(),
      serviceCharge: (json['service_charge'] as num).toDouble(),
      total: (json['total'] as num).toDouble(),
      currency: json['currency'] as String,
      notes: json['notes'] as String?,
      placedAt: DateTime.parse(json['placed_at'] as String),
      completedAt: json['completed_at'] != null ? DateTime.parse(json['completed_at'] as String) : null,
      paymentStatus: json['payment_status'] as String? ?? 'pending',
      paymentReference: json['payment_reference'] as String?,
      paymentMethod: json['payment_method'] as String?,
      items: items,
    );
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = {
      'restaurant_id': restaurantId,
      'customer_id': customerId,
      'qr_token_id': qrTokenId,
      'table_label': tableLabel,
      'status': status.name,
      'subtotal': subtotal,
      'tax': tax,
      'service_charge': serviceCharge,
      'total': total,
      'currency': currency,
      'notes': notes,
      'placed_at': placedAt.toIso8601String(),
      'completed_at': completedAt?.toIso8601String(),
      'payment_status': paymentStatus,
      'payment_reference': paymentReference,
      'payment_method': paymentMethod,
    };
    if (id.isNotEmpty) {
      data['id'] = id;
    }
    return data;
  }

  Order copyWith({
    String? id,
    String? restaurantId,
    String? customerId,
    String? qrTokenId,
    String? tableLabel,
    OrderStatus? status,
    double? subtotal,
    double? tax,
    double? serviceCharge,
    double? total,
    String? currency,
    String? notes,
    DateTime? placedAt,
    DateTime? completedAt,
    String? paymentStatus,
    String? paymentReference,
    String? paymentMethod,
    List<OrderItem>? items,
  }) {
    return Order(
      id: id ?? this.id,
      restaurantId: restaurantId ?? this.restaurantId,
      customerId: customerId ?? this.customerId,
      qrTokenId: qrTokenId ?? this.qrTokenId,
      tableLabel: tableLabel ?? this.tableLabel,
      status: status ?? this.status,
      subtotal: subtotal ?? this.subtotal,
      tax: tax ?? this.tax,
      serviceCharge: serviceCharge ?? this.serviceCharge,
      total: total ?? this.total,
      currency: currency ?? this.currency,
      notes: notes ?? this.notes,
      placedAt: placedAt ?? this.placedAt,
      completedAt: completedAt ?? this.completedAt,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      paymentReference: paymentReference ?? this.paymentReference,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      items: items ?? this.items,
    );
  }
}
