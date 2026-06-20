import 'package:flutter/foundation.dart';
import '../models/menu_item.dart';
import '../models/order.dart';
import '../models/order_item.dart';
import '../repositories/order_repository.dart';

class CartProvider extends ChangeNotifier {
  CartProvider(this._orderRepository);

  final OrderRepository _orderRepository;

  final Map<MenuItem, int> _items = {};
  String? _notes;
  bool _isCheckingOut = false;
  String? _checkoutError;

  Map<MenuItem, int> get items => _items;
  int get itemCount => _items.values.fold(0, (sum, qty) => sum + qty);
  String? get notes => _notes;
  bool get isCheckingOut => _isCheckingOut;
  String? get checkoutError => _checkoutError;

  double get subtotal => _items.entries.fold(0.0, (sum, entry) => sum + (entry.key.price * entry.value));
  double get tax => subtotal * 0.08; // 8% tax
  double get serviceCharge => subtotal * 0.05; // 5% service charge
  double get total => subtotal + tax + serviceCharge;

  void addItem(MenuItem item) {
    // Check if the item already exists in the cart by comparing fields, as instances may vary
    final existingKey = _items.keys.firstWhere(
      (k) => k.id == item.id,
      orElse: () => const MenuItem(id: '', restaurantId: '', name: '', price: 0, currency: '', category: '', isAvailable: false, sortOrder: 0),
    );

    if (existingKey.id.isNotEmpty) {
      _items[existingKey] = _items[existingKey]! + 1;
    } else {
      _items[item] = 1;
    }
    notifyListeners();
  }

  void removeItem(MenuItem item) {
    final existingKey = _items.keys.firstWhere(
      (k) => k.id == item.id,
      orElse: () => const MenuItem(id: '', restaurantId: '', name: '', price: 0, currency: '', category: '', isAvailable: false, sortOrder: 0),
    );

    if (existingKey.id.isNotEmpty) {
      if (_items[existingKey] == 1) {
        _items.remove(existingKey);
      } else {
        _items[existingKey] = _items[existingKey]! - 1;
      }
      notifyListeners();
    }
  }

  void updateQuantity(MenuItem item, int quantity) {
    final existingKey = _items.keys.firstWhere(
      (k) => k.id == item.id,
      orElse: () => const MenuItem(id: '', restaurantId: '', name: '', price: 0, currency: '', category: '', isAvailable: false, sortOrder: 0),
    );

    final keyToUse = existingKey.id.isNotEmpty ? existingKey : item;
    if (quantity <= 0) {
      _items.remove(keyToUse);
    } else {
      _items[keyToUse] = quantity;
    }
    notifyListeners();
  }

  void clearCart() {
    _items.clear();
    _notes = null;
    _checkoutError = null;
    notifyListeners();
  }

  void setNotes(String? notes) {
    _notes = notes;
    notifyListeners();
  }

  Future<Order?> checkout({
    required String restaurantId,
    required String? customerId,
    required String? qrTokenId,
    required String? tableLabel,
  }) async {
    if (_items.isEmpty) return null;

    _isCheckingOut = true;
    _checkoutError = null;
    notifyListeners();

    try {
      final order = Order(
        id: '',
        restaurantId: restaurantId,
        customerId: customerId,
        qrTokenId: qrTokenId,
        tableLabel: tableLabel,
        status: OrderStatus.pending,
        subtotal: subtotal,
        tax: tax,
        serviceCharge: serviceCharge,
        total: total,
        currency: _items.keys.first.currency,
        notes: _notes,
        placedAt: DateTime.now(),
        paymentStatus: 'pending',
      );

      final orderItems = _items.entries.map((entry) {
        return OrderItem(
          id: '',
          orderId: '',
          menuItemId: entry.key.id,
          restaurantId: restaurantId,
          nameSnapshot: entry.key.name,
          unitPrice: entry.key.price,
          quantity: entry.value,
          lineTotal: entry.key.price * entry.value,
          status: OrderItemStatus.pending,
        );
      }).toList();

      final createdOrder = await _orderRepository.createOrder(order, orderItems);
      clearCart();
      return createdOrder;
    } catch (e) {
      _checkoutError = e.toString();
      return null;
    } finally {
      _isCheckingOut = false;
      notifyListeners();
    }
  }
}
