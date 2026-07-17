import 'package:flutter/foundation.dart';

import '../models/menu_item.dart';
import '../models/order.dart';
import '../repositories/http_order_repository.dart';

/// In-memory cart + checkout. Place-order lives here; OrderTracking lives
/// in its own provider (added in Step 8 with the WebSocket client).
class CartProvider extends ChangeNotifier {
  CartProvider(this._orders);
  final HttpOrderRepository _orders;

  final Map<MenuItem, int> _items = {};
  String? _notes;
  String? _tableId;
  bool _isDelivery = false;
  bool _isCheckingOut = false;
  String? _checkoutError;
  Order? _lastPlaced;

  Map<MenuItem, int> get items => Map.unmodifiable(_items);
  int get itemCount => _items.values.fold(0, (s, q) => s + q);
  String? get notes => _notes;
  String? get tableId => _tableId;
  bool get isDelivery => _isDelivery;
  bool get isCheckingOut => _isCheckingOut;
  String? get checkoutError => _checkoutError;
  Order? get lastPlacedOrder => _lastPlaced;

  double get subtotal =>
      _items.entries.fold(0, (s, e) => s + e.key.price * e.value);
  double get total => subtotal; // in_restaurant — no fees

  void setTableId(String? tableId) {
    _tableId = tableId;
    _isDelivery = false; // scanned table implies dine-in
    notifyListeners();
  }

  void startDelivery() {
    _tableId = null;
    _isDelivery = true;
    notifyListeners();
  }

  void addItem(MenuItem item) {
    if (!item.isInStock) return;
    _items.update(item, (q) => q + 1, ifAbsent: () => 1);
    notifyListeners();
  }

  void removeItem(MenuItem item) {
    if (!_items.containsKey(item)) return;
    final q = (_items[item] ?? 0) - 1;
    if (q <= 0) {
      _items.remove(item);
    } else {
      _items[item] = q;
    }
    notifyListeners();
  }

  void setQuantity(MenuItem item, int quantity) {
    if (quantity <= 0) {
      _items.remove(item);
    } else {
      _items[item] = quantity;
    }
    notifyListeners();
  }

  void clear() {
    _items.clear();
    _notes = null;
    _tableId = null;
    _checkoutError = null;
    notifyListeners();
  }

  Future<Order?> placeInRestaurant({required String waiterId}) async {
    if (_items.isEmpty) {
      _checkoutError = 'Cart is empty.';
      notifyListeners();
      return null;
    }
    _isCheckingOut = true;
    _checkoutError = null;
    notifyListeners();
    try {
      final order = await _orders.placeInRestaurant(
        PlaceInRestaurantInput(
          tableId: _tableId,
          waiterId: waiterId,
          items: _items.entries
              .map((e) => (item: e.key, quantity: e.value))
              .toList(),
          notes: _notes,
        ),
      );
      _lastPlaced = order;
      clear();
      return order;
    } catch (e) {
      _checkoutError = e.toString();
      return null;
    } finally {
      _isCheckingOut = false;
      notifyListeners();
    }
  }
}