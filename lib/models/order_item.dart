enum OrderItemStatus {
  pending,
  preparing,
  ready,
  served,
  cancelled;

  static OrderItemStatus fromString(String? val) {
    return OrderItemStatus.values.firstWhere(
      (e) => e.name == val,
      orElse: () => OrderItemStatus.pending,
    );
  }
}

class OrderItem {
  const OrderItem({
    required this.id,
    required this.orderId,
    this.menuItemId,
    required this.restaurantId,
    required this.nameSnapshot,
    required this.unitPrice,
    required this.quantity,
    required this.lineTotal,
    required this.status,
    this.notes,
  });

  final String id;
  final String orderId;
  final String? menuItemId;
  final String restaurantId;
  final String nameSnapshot;
  final double unitPrice;
  final int quantity;
  final double lineTotal;
  final OrderItemStatus status;
  final String? notes;

  factory OrderItem.fromJson(Map<String, dynamic> json) {
    final double unitPrice = (json['unit_price'] as num).toDouble();
    final int quantity = json['quantity'] as int;
    return OrderItem(
      id: json['id'] as String,
      orderId: json['order_id'] as String,
      menuItemId: json['menu_item_id'] as String?,
      restaurantId: json['restaurant_id'] as String,
      nameSnapshot: json['name_snapshot'] as String,
      unitPrice: unitPrice,
      quantity: quantity,
      lineTotal: (json['line_total'] as num?)?.toDouble() ?? (unitPrice * quantity),
      status: OrderItemStatus.fromString(json['status'] as String?),
      notes: json['notes'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = {
      'order_id': orderId,
      'menu_item_id': menuItemId,
      'restaurant_id': restaurantId,
      'name_snapshot': nameSnapshot,
      'unit_price': unitPrice,
      'quantity': quantity,
      'status': status.name,
      'notes': notes,
    };
    if (id.isNotEmpty) {
      data['id'] = id;
    }
    return data;
  }
}
