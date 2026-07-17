import '../models/menu_item.dart';
import '../models/order.dart';
import '../services/api_client.dart';

class PlaceInRestaurantInput {
  const PlaceInRestaurantInput({
    required this.waiterId,
    required this.items,
    this.tableId,
    this.notes,
  });
  final String? tableId;
  final String waiterId;
  final List<({MenuItem item, int quantity})> items;
  final String? notes;
}

abstract class OrderRepository {
  Future<Order> placeInRestaurant(PlaceInRestaurantInput input);
}

class HttpOrderRepository implements OrderRepository {
  HttpOrderRepository(this._api);
  final ApiClient _api;

  @override
  Future<Order> placeInRestaurant(PlaceInRestaurantInput input) async {
    final res = await _api.post('/api/orders/in-restaurant', body: {
      if (input.tableId != null) 'tableId': input.tableId,
      'waiterId': input.waiterId,
      if (input.notes != null && input.notes!.isNotEmpty) 'notes': input.notes,
      'items': input.items
          .map((e) => {'menuItemId': e.item.id, 'quantity': e.quantity})
          .toList(),
    });
    return Order.fromJson(
      Map<String, dynamic>.from(res['order']),
      (res['order']['items'] as List? ?? [])
          .cast<Map<String, dynamic>>()
          .map(OrderItem.fromJson)
          .toList(),
    );
  }
}