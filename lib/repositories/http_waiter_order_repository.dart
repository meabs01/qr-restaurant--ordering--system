import '../models/order.dart';
import '../services/api_client.dart';

abstract class WaiterOrderRepository {
  Future<List<Order>> listAssigned();
  Future<Order> updateStatus({required String orderId, required OrderStatus status});
}

class HttpWaiterOrderRepository implements WaiterOrderRepository {
  HttpWaiterOrderRepository(this._api);
  final ApiClient _api;

  @override
  Future<List<Order>> listAssigned() async {
    final res = await _api.get('/api/waiter/orders');
    final rows = (res['orders'] as List).cast<Map<String, dynamic>>();
    return rows
        .map((j) => Order.fromJson(j, (j['items'] as List? ?? const [])
            .cast<Map<String, dynamic>>()
            .map(OrderItem.fromJson)
            .toList()))
        .toList();
  }

  @override
  Future<Order> updateStatus({
    required String orderId,
    required OrderStatus status,
  }) async {
    final res = await _api.post('/api/waiter/orders/$orderId/status',
        body: {'status': status.value});
    final o = Map<String, dynamic>.from(res['order']);
    return Order.fromJson(
      o,
      (o['items'] as List? ?? const [])
          .cast<Map<String, dynamic>>()
          .map(OrderItem.fromJson)
          .toList(),
    );
  }
}