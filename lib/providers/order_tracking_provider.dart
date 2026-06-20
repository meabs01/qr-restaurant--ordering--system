import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/order.dart';
import '../repositories/order_repository.dart';
import '../services/notification_service.dart';

class OrderTrackingProvider extends ChangeNotifier {
  OrderTrackingProvider(this._orderRepository, this._notificationService);

  final OrderRepository _orderRepository;
  final NotificationService _notificationService;

  Order? _trackedOrder;
  bool _isLoading = false;
  String? _error;
  StreamSubscription<Order>? _subscription;

  Order? get trackedOrder => _trackedOrder;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> startTracking(String orderId) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _trackedOrder = await _orderRepository.getOrder(orderId);
      _isLoading = false;
      notifyListeners();

      // Subscribe to real-time status updates (Supabase WebSocket or local mock channel)
      _subscription?.cancel();
      _subscription = _orderRepository.streamOrderStatus(orderId).listen(
        (updatedOrder) {
          final oldStatus = _trackedOrder?.status;
          _trackedOrder = updatedOrder;
          notifyListeners();

          // Trigger push/in-app alert if status changed
          if (oldStatus != null && oldStatus != updatedOrder.status) {
            final statusStr = updatedOrder.status.label;
            _notificationService.triggerMockNotification(
              'Order Status Update',
              'Your order status is now: $statusStr',
            );
          }
        },
        onError: (e) {
          _error = e.toString();
          notifyListeners();
        },
      );
    } catch (e) {
      _isLoading = false;
      _error = e.toString();
      notifyListeners();
    }
  }

  void stopTracking() {
    _subscription?.cancel();
    _subscription = null;
    _trackedOrder = null;
    _error = null;
  }

  Future<void> updatePayment({required String status, required String reference, required String method}) async {
    final order = _trackedOrder;
    if (order == null) return;

    try {
      final updated = await _orderRepository.updateOrderPayment(order.id, status: status, reference: reference, method: method);
      _trackedOrder = updated;
      notifyListeners();
    } catch (_) {}
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
