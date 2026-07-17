import '../models/order.dart';
import '../services/api_client.dart';

class PlaceRemoteInput {
  const PlaceRemoteInput({
    required this.dispatcherId,
    required this.deliveryAddress,
    required this.distanceKm,
    required this.items,
    this.notes,
  });
  final String dispatcherId;
  final String deliveryAddress;
  final double distanceKm;
  final List<({String menuItemId, int quantity})> items;
  final String? notes;
}

abstract class RemoteOrderRepository {
  Future<Order> placeRemote(PlaceRemoteInput input);
  Future<Order> setStatus(String orderId, OrderStatus status);
}

class HttpRemoteOrderRepository implements RemoteOrderRepository {
  HttpRemoteOrderRepository(this._api);
  final ApiClient _api;

  @override
  Future<Order> placeRemote(PlaceRemoteInput input) async {
    final res = await _api.post('/api/dispatcher/remote', body: {
      'dispatcherId': input.dispatcherId,
      'deliveryAddress': input.deliveryAddress,
      'distanceKm': input.distanceKm,
      if (input.notes != null && input.notes!.isNotEmpty) 'notes': input.notes,
      'items': input.items
          .map((e) => {'menuItemId': e.menuItemId, 'quantity': e.quantity})
          .toList(),
    });
    return Order.fromJson(Map<String, dynamic>.from(res['order']));
  }

  @override
  Future<Order> setStatus(String orderId, OrderStatus status) async {
    final res =
        await _api.post('/api/dispatcher/$orderId/status', body: {'status': status.value});
    return Order.fromJson(Map<String, dynamic>.from(res['order']));
  }
}