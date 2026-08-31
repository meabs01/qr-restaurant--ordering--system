import '../models/order.dart';
import '../services/api_client.dart';

/// Customer-facing order lookup. Backed by GET /api/orders/mine, /:id, and
/// the public tracker endpoint. The tracker (public) returns a slim order
/// shape that omits customer info — that's intentional per locked-in spec §5.
abstract class OrderLookupRepository {
  Future<List<Order>> listMine();
  Future<Order> getById(String orderId);
  Future<Order> trackByCode(String code);
  Future<void> cancel(String orderId);
  Future<bool> emailReceipt(String orderId, [String? email]);
}

class HttpOrderLookupRepository implements OrderLookupRepository {
  HttpOrderLookupRepository(this._api);
  final ApiClient _api;

  Order _parseOrder(Map<String, dynamic> json) {
    return Order.fromJson(
      json,
      (json['items'] as List? ?? const [])
          .cast<Map<String, dynamic>>()
          .map(OrderItem.fromJson)
          .toList(),
    );
  }

  @override
  Future<List<Order>> listMine() async {
    final res = await _api.get('/api/orders/mine');
    final rows = (res['orders'] as List).cast<Map<String, dynamic>>();
    return rows.map(_parseOrder).toList();
  }

  @override
  Future<Order> getById(String orderId) async {
    final res = await _api.get('/api/orders/$orderId');
    return _parseOrder(Map<String, dynamic>.from(res['order']));
  }

  @override
  Future<Order> trackByCode(String code) async {
    final res = await _api.get('/api/payments/track/$code');
    // Public payload (`{order: {...}}`) only has a subset of fields;
    // Order.fromJson tolerates missing keys via the `?? ''` / `?? 0` defaults.
    return Order.fromJson(Map<String, dynamic>.from(res['order']));
  }

  /// Cancel an order. Server only allows this from `placed` / `payment_confirmed`.
  @override
  Future<void> cancel(String orderId) async {
    await _api.post('/api/orders/$orderId/cancel');
  }

  @override
  Future<bool> emailReceipt(String orderId, [String? email]) async {
    final res = await _api.post(
      '/api/orders/$orderId/email-receipt',
      body: email != null ? {'email': email} : {},
    );
    return res['ok'] as bool? ?? false;
  }
}