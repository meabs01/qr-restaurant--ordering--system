/// Order model — one table, two order types (`in_restaurant` | `remote`).
/// The status state machine differs per type:
/// - in_restaurant: placed → payment_confirmed → preparing → ready → served → completed (+ cancelled)
/// - remote:        placed → payment_confirmed → preparing → dispatched → out_for_delivery → delivered → completed (+ cancelled)
enum OrderType {
  inRestaurant('in_restaurant'),
  remote('remote');

  const OrderType(this.value);
  final String value;

  String get label => switch (this) {
        OrderType.inRestaurant => 'In restaurant',
        OrderType.remote => 'Delivery',
      };

  static OrderType fromString(String? v) => switch (v) {
        'remote' => OrderType.remote,
        _ => OrderType.inRestaurant,
      };
}

enum OrderStatus {
  placed,
  paymentConfirmed,
  preparing,
  ready,
  dispatched,
  outForDelivery,
  served,
  delivered,
  completed,
  cancelled;

  String get value => switch (this) {
        OrderStatus.placed => 'placed',
        OrderStatus.paymentConfirmed => 'payment_confirmed',
        OrderStatus.preparing => 'preparing',
        OrderStatus.ready => 'ready',
        OrderStatus.dispatched => 'dispatched',
        OrderStatus.outForDelivery => 'out_for_delivery',
        OrderStatus.served => 'served',
        OrderStatus.delivered => 'delivered',
        OrderStatus.completed => 'completed',
        OrderStatus.cancelled => 'cancelled',
      };

  String get label => switch (this) {
        OrderStatus.placed => 'Placed',
        OrderStatus.paymentConfirmed => 'Payment confirmed',
        OrderStatus.preparing => 'Preparing',
        OrderStatus.ready => 'Ready',
        OrderStatus.dispatched => 'Dispatched',
        OrderStatus.outForDelivery => 'Out for delivery',
        OrderStatus.served => 'Served',
        OrderStatus.delivered => 'Delivered',
        OrderStatus.completed => 'Completed',
        OrderStatus.cancelled => 'Cancelled',
      };

  /// The stepper steps shown to the customer, in order. Different for
  /// in-restaurant vs remote (locked-in spec).
  static List<OrderStatus> flowSteps(OrderType type) => switch (type) {
        OrderType.inRestaurant => const [
            OrderStatus.placed,
            OrderStatus.paymentConfirmed,
            OrderStatus.preparing,
            OrderStatus.ready,
            OrderStatus.served,
          ],
        OrderType.remote => const [
            OrderStatus.placed,
            OrderStatus.paymentConfirmed,
            OrderStatus.preparing,
            OrderStatus.dispatched,
            OrderStatus.outForDelivery,
            OrderStatus.delivered,
          ],
      };

  static OrderStatus fromString(String? value) => switch (value) {
        'payment_confirmed' => OrderStatus.paymentConfirmed,
        'preparing' => OrderStatus.preparing,
        'ready' => OrderStatus.ready,
        'dispatched' => OrderStatus.dispatched,
        'out_for_delivery' => OrderStatus.outForDelivery,
        'served' => OrderStatus.served,
        'delivered' => OrderStatus.delivered,
        'completed' => OrderStatus.completed,
        'cancelled' => OrderStatus.cancelled,
        _ => OrderStatus.placed,
      };
}

class Order {
  const Order({
    required this.id,
    required this.orderType,
    required this.status,
    required this.customerId,
    required this.restaurantId,
    required this.subtotal,
    required this.total,
    required this.placedAt,
    required this.trackerCode,
    this.tableId,
    this.tableLabel,
    this.waiterId,
    this.waiterName,
    this.deliveryAddress,
    this.dispatcherId,
    this.dispatcherName,
    this.distanceKm,
    this.dispatchFee,
    this.paystackReference,
    this.receiptToken,
    this.items = const [],
  });

  final String id;
  final OrderType orderType;
  final OrderStatus status;
  final String customerId;
  final String restaurantId;

  // in_restaurant
  final String? tableId;
  final String? tableLabel;
  final String? waiterId;
  final String? waiterName;

  // remote
  final String? deliveryAddress;
  final String? dispatcherId;
  final String? dispatcherName;
  final double? distanceKm;
  final double? dispatchFee;

  // money
  final double subtotal;
  final double total;

  final String? paystackReference;
  final String? receiptToken;

  final DateTime placedAt;
  final String trackerCode;

  final List<OrderItem> items;

  factory Order.fromJson(
    Map<String, dynamic> json, [
    List<OrderItem> items = const [],
  ]) {
    double parseDouble(Object? v) => switch (v) {
          num() => v.toDouble(),
          String() => double.tryParse(v) ?? 0,
          _ => 0,
        };

    return Order(
      id: json['id'] as String,
      orderType: OrderType.fromString(json['orderType'] as String?),
      status: OrderStatus.fromString(json['status'] as String?),
      customerId: json['customerId'] as String? ?? '',
      restaurantId: json['restaurantId'] as String? ?? '',
      tableId: json['tableId'] as String?,
      tableLabel: json['tableLabel'] as String?,
      waiterId: json['waiterId'] as String?,
      waiterName: json['waiterName'] as String?,
      deliveryAddress: json['deliveryAddress'] as String?,
      dispatcherId: json['dispatcherId'] as String?,
      dispatcherName: json['dispatcherName'] as String?,
      distanceKm: json['distanceKm'] == null
          ? null
          : parseDouble(json['distanceKm']),
      dispatchFee: json['dispatchFee'] == null
          ? null
          : parseDouble(json['dispatchFee']),
      subtotal: parseDouble(json['subtotal']),
      total: parseDouble(json['total']),
      paystackReference: json['paystackReference'] as String?,
      receiptToken: json['receiptToken'] as String?,
      placedAt: DateTime.parse(json['placedAt'] as String),
      trackerCode: json['trackerCode'] as String? ?? '',
      items: items,
    );
  }
}

class OrderItem {
  const OrderItem({
    required this.id,
    required this.orderId,
    required this.menuItemId,
    required this.name,
    required this.quantity,
    required this.unitPrice,
    required this.lineTotal,
  });

  final String id;
  final String orderId;
  final String menuItemId;
  final String name;
  final int quantity;
  final double unitPrice;
  final double lineTotal;

  factory OrderItem.fromJson(Map<String, dynamic> json) {
    double parseDouble(Object? v) => switch (v) {
          num() => v.toDouble(),
          String() => double.tryParse(v) ?? 0,
          _ => 0,
        };

    return OrderItem(
      id: json['id'] as String,
      orderId: json['orderId'] as String? ?? '',
      menuItemId: json['menuItemId'] as String? ?? '',
      name: json['name'] as String? ?? '',
      quantity: (json['quantity'] as num).toInt(),
      unitPrice: parseDouble(json['unitPrice']),
      lineTotal: parseDouble(json['lineTotal']),
    );
  }
}