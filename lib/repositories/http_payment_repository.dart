import '../core/errors/api_failure.dart';
import '../models/order.dart';
import '../services/api_client.dart';

class InitializePaymentResult {
  const InitializePaymentResult({
    required this.reference,
    required this.authorizationUrl,
    required this.isMock,
  });
  final String reference;
  final String authorizationUrl;
  final bool isMock;
}

class VerifyPaymentResult {
  const VerifyPaymentResult({required this.order, required this.paymentQrToken});
  final Order order;
  final String? paymentQrToken;
}

class ConsumeQrResult {
  const ConsumeQrResult({
    required this.ok,
    this.error,
    this.purpose,
    this.status,
  });
  final bool ok;
  final String? error;
  final String? purpose;
  final int? status;
}

abstract class PaymentRepository {
  Future<InitializePaymentResult> initialize({required String orderId, String? callbackUrl});
  Future<VerifyPaymentResult> verify({required String orderId, required String reference});
  Future<ConsumeQrResult> consumeQr({required String token});
  Future<Map<String, dynamic>> trackByCode(String code);
}

class HttpPaymentRepository implements PaymentRepository {
  HttpPaymentRepository(this._api);
  final ApiClient _api;

  @override
  Future<InitializePaymentResult> initialize({
    required String orderId,
    String? callbackUrl,
  }) async {
    final res = await _api.post('/api/payments/initialize', body: {
      'orderId': orderId,
      if (callbackUrl != null) 'callbackUrl': callbackUrl,
    });
    return InitializePaymentResult(
      reference: res['reference'] as String,
      authorizationUrl: res['authorizationUrl'] as String,
      isMock: res['isMock'] as bool? ?? false,
    );
  }

  @override
  Future<VerifyPaymentResult> verify({
    required String orderId,
    required String reference,
  }) async {
    final res = await _api.post('/api/payments/verify', body: {
      'orderId': orderId,
      'reference': reference,
    });
    final rawOrder = Map<String, dynamic>.from(res['order']);
    final order = Order.fromJson(
      rawOrder,
      (rawOrder['items'] as List? ?? const [])
          .cast<Map<String, dynamic>>()
          .map(OrderItem.fromJson)
          .toList(),
    );
    return VerifyPaymentResult(
      order: order,
      paymentQrToken: res['paymentQrToken'] as String?,
    );
  }

  @override
  Future<ConsumeQrResult> consumeQr({required String token}) async {
    try {
      final res = await _api.post('/api/payments/consume', body: {'token': token});
      return ConsumeQrResult(
        ok: true,
        purpose: res['purpose'] as String?,
      );
    } on ApiFailure catch (error) {
      return ConsumeQrResult(
        ok: false,
        error: error.code,
        status: error.status,
      );
    } catch (_) {
      return const ConsumeQrResult(ok: false, error: 'consume_failed');
    }
  }

  @override
  Future<Map<String, dynamic>> trackByCode(String code) async {
    final res = await _api.get('/api/payments/track/$code');
    return Map<String, dynamic>.from(res['order']);
  }
}