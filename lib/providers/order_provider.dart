import 'package:flutter/foundation.dart';

import '../models/order.dart';
import '../repositories/http_payment_repository.dart';
import '../repositories/http_waiter_order_repository.dart';

/// Customer-side order tracking. Holds the in-progress order, the payment
/// QR (after verify), and the consume state (waiter scan).
class OrderProvider extends ChangeNotifier {
  OrderProvider(this._payments);

  final HttpPaymentRepository _payments;

  Order? _lastOrder;
  String? _paymentQrToken;
  String? _pendingReference;
  bool _isInitializing = false;
  bool _isVerifying = false;
  String? _error;

  Order? get lastOrder => _lastOrder;
  String? get paymentQrToken => _paymentQrToken;
  bool get isInitializing => _isInitializing;
  bool get isVerifying => _isVerifying;
  String? get error => _error;

  Future<InitializePaymentResult?> initializePayment({
    required String orderId,
    String? callbackUrl,
  }) async {
    _isInitializing = true;
    _error = null;
    notifyListeners();
    try {
      final result = await _payments.initialize(
        orderId: orderId,
        callbackUrl: callbackUrl,
      );
      _pendingReference = result.reference;
      return result;
    } catch (e) {
      _error = e.toString();
      return null;
    } finally {
      _isInitializing = false;
      notifyListeners();
    }
  }

  Future<bool> verifyPayment({
    required String orderId,
    String? reference,
  }) async {
    final ref = reference ?? _pendingReference;
    if (ref == null) {
      _error = 'No payment reference.';
      notifyListeners();
      return false;
    }
    _isVerifying = true;
    _error = null;
    notifyListeners();
    try {
      final result = await _payments.verify(orderId: orderId, reference: ref);
      _lastOrder = result.order;
      _paymentQrToken = result.paymentQrToken;
      return true;
    } catch (e) {
      _error = e.toString();
      return false;
    } finally {
      _isVerifying = false;
      notifyListeners();
    }
  }

  /// Used by the waiter's scanner. Calls the atomic consume endpoint and
  /// surfaces a typed result so the scanner UI can render distinct errors
  /// (expired / already-used / not-found) per locked-in spec §2 item 2.
  Future<ConsumeQrResult> consumeQr(String token) async {
    try {
      final result = await _payments.consumeQr(token: token);
      notifyListeners();
      return result;
    } catch (_) {
      return const ConsumeQrResult(ok: false, error: 'consume_failed');
    }
  }
}

/// Waiter-side order tracking — list + update.
class WaiterOrderProvider extends ChangeNotifier {
  WaiterOrderProvider(this._repo);
  final HttpWaiterOrderRepository _repo;

  List<Order> _orders = [];
  bool _isLoading = false;
  String? _error;

  List<Order> get orders => List.unmodifiable(_orders);
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> load() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _orders = await _repo.listAssigned();
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> updateStatus(String orderId, OrderStatus next) async {
    try {
      final updated = await _repo.updateStatus(orderId: orderId, status: next);
      _orders = _orders.map((o) => o.id == updated.id ? updated : o).toList();
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }
}