import 'dart:async';
import 'dart:math';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/order.dart';
import '../models/order_item.dart';

abstract class OrderRepository {
  Future<Order> createOrder(Order order, List<OrderItem> items);
  Future<Order> getOrder(String orderId);
  Future<List<Order>> getActiveOrders(String restaurantId);
  Future<Order> updateOrderStatus(String orderId, OrderStatus status);
  Future<Order> updateOrderPayment(String orderId, {required String status, required String reference, required String method});
  Stream<Order> streamOrderStatus(String orderId);
}

class SupabaseOrderRepository implements OrderRepository {
  SupabaseOrderRepository(this._client);

  final SupabaseClient? _client;

  // Local state for Mock Mode
  static final List<Order> _mockOrders = [];
  static final StreamController<Order> _statusStreamController = StreamController<Order>.broadcast();

  @override
  Future<Order> createOrder(Order order, List<OrderItem> items) async {
    final client = _client;
    final generatedOrderId = 'ord-${DateTime.now().millisecondsSinceEpoch}';
    final createdOrder = order.copyWith(
      id: generatedOrderId,
      items: items.map((i) => OrderItem(
        id: 'ordi-${Random().nextInt(999999)}',
        orderId: generatedOrderId,
        menuItemId: i.menuItemId,
        restaurantId: i.restaurantId,
        nameSnapshot: i.nameSnapshot,
        unitPrice: i.unitPrice,
        quantity: i.quantity,
        lineTotal: i.lineTotal,
        status: OrderItemStatus.pending,
      )).toList(),
    );

    if (client == null || order.restaurantId.startsWith('mock-')) {
      await Future.delayed(const Duration(milliseconds: 500));
      _mockOrders.add(createdOrder);
      _statusStreamController.add(createdOrder);
      return createdOrder;
    }

    try {
      // 1. Insert Order
      final orderJson = createdOrder.toJson();
      final orderResponse = await client.from('orders').insert(orderJson).select().single();
      final savedOrder = Order.fromJson(Map<String, dynamic>.from(orderResponse));

      // 2. Insert Order Items
      final itemsJson = createdOrder.items.map((item) {
        final data = item.toJson();
        data['order_id'] = savedOrder.id;
        return data;
      }).toList();

      final itemsResponse = await client.from('order_items').insert(itemsJson).select();
      final savedItems = (itemsResponse as List)
          .map((data) => OrderItem.fromJson(Map<String, dynamic>.from(data)))
          .toList();

      return savedOrder.copyWith(items: savedItems);
    } catch (e) {
      throw Exception('Failed to create order: ${e.toString()}');
    }
  }

  @override
  Future<Order> getOrder(String orderId) async {
    final client = _client;
    if (client == null || orderId.startsWith('ord-')) {
      await Future.delayed(const Duration(milliseconds: 200));
      return _mockOrders.firstWhere((o) => o.id == orderId, orElse: () => throw Exception('Order not found'));
    }

    try {
      final orderRes = await client.from('orders').select().eq('id', orderId).single();
      final itemsRes = await client.from('order_items').select().eq('order_id', orderId);
      final items = (itemsRes as List)
          .map((data) => OrderItem.fromJson(Map<String, dynamic>.from(data)))
          .toList();

      return Order.fromJson(Map<String, dynamic>.from(orderRes), items);
    } catch (e) {
      throw Exception('Failed to fetch order: ${e.toString()}');
    }
  }

  @override
  Future<List<Order>> getActiveOrders(String restaurantId) async {
    final client = _client;
    if (client == null || restaurantId.startsWith('mock-')) {
      await Future.delayed(const Duration(milliseconds: 300));
      return _mockOrders.where((o) => o.restaurantId == restaurantId).toList();
    }

    try {
      final ordersRes = await client
          .from('orders')
          .select('*, order_items(*)')
          .eq('restaurant_id', restaurantId)
          .order('placed_at', ascending: false);

      return (ordersRes as List).map((orderData) {
        final orderMap = Map<String, dynamic>.from(orderData);
        final itemsList = (orderMap['order_items'] as List? ?? [])
            .map((itemData) => OrderItem.fromJson(Map<String, dynamic>.from(itemData)))
            .toList();
        return Order.fromJson(orderMap, itemsList);
      }).toList();
    } catch (e) {
      throw Exception('Failed to fetch active orders: ${e.toString()}');
    }
  }

  @override
  Future<Order> updateOrderStatus(String orderId, OrderStatus status) async {
    final client = _client;
    if (client == null || orderId.startsWith('ord-')) {
      await Future.delayed(const Duration(milliseconds: 300));
      final index = _mockOrders.indexWhere((o) => o.id == orderId);
      if (index != -1) {
        final updated = _mockOrders[index].copyWith(
          status: status,
          completedAt: status == OrderStatus.completed ? DateTime.now() : null,
        );
        _mockOrders[index] = updated;
        _statusStreamController.add(updated);
        return updated;
      }
      throw Exception('Order not found');
    }

    try {
      final updateData = {
        'status': status.name,
        'completed_at': status == OrderStatus.completed ? DateTime.now().toIso8601String() : null,
        'updated_at': DateTime.now().toIso8601String(),
      };
      final orderRes = await client
          .from('orders')
          .update(updateData)
          .eq('id', orderId)
          .select()
          .single();

      final itemsRes = await client.from('order_items').select().eq('order_id', orderId);
      final items = (itemsRes as List)
          .map((data) => OrderItem.fromJson(Map<String, dynamic>.from(data)))
          .toList();

      return Order.fromJson(Map<String, dynamic>.from(orderRes), items);
    } catch (e) {
      throw Exception('Failed to update order status: ${e.toString()}');
    }
  }

  @override
  Future<Order> updateOrderPayment(String orderId, {required String status, required String reference, required String method}) async {
    final client = _client;
    if (client == null || orderId.startsWith('ord-')) {
      final index = _mockOrders.indexWhere((o) => o.id == orderId);
      if (index != -1) {
        final updated = _mockOrders[index].copyWith(
          paymentStatus: status,
          paymentReference: reference,
          paymentMethod: method,
          status: status == 'paid' ? OrderStatus.confirmed : _mockOrders[index].status,
        );
        _mockOrders[index] = updated;
        _statusStreamController.add(updated);
        return updated;
      }
      throw Exception('Order not found');
    }

    try {
      final updateData = {
        'payment_status': status,
        'payment_reference': reference,
        'payment_method': method,
        'status': status == 'paid' ? 'confirmed' : 'pending',
        'updated_at': DateTime.now().toIso8601String(),
      };
      final orderRes = await client
          .from('orders')
          .update(updateData)
          .eq('id', orderId)
          .select()
          .single();

      final itemsRes = await client.from('order_items').select().eq('order_id', orderId);
      final items = (itemsRes as List)
          .map((data) => OrderItem.fromJson(Map<String, dynamic>.from(data)))
          .toList();

      return Order.fromJson(Map<String, dynamic>.from(orderRes), items);
    } catch (e) {
      throw Exception('Failed to update order payment: ${e.toString()}');
    }
  }

  @override
  Stream<Order> streamOrderStatus(String orderId) {
    final client = _client;
    if (client == null || orderId.startsWith('ord-')) {
      return _statusStreamController.stream.where((o) => o.id == orderId);
    }

    final controller = StreamController<Order>();
    
    final channel = client.channel('public:orders:id=eq.$orderId');
    
    channel.onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: 'orders',
      filter: PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'id',
        value: orderId,
      ),
      callback: (payload) async {
        try {
          final updatedOrder = await getOrder(orderId);
          if (!controller.isClosed) {
            controller.add(updatedOrder);
          }
        } catch (_) {}
      },
    ).subscribe();

    controller.onCancel = () {
      channel.unsubscribe();
      controller.close();
    };

    return controller.stream;
  }
}
