import '../models/people.dart';
import '../services/api_client.dart';

abstract class DispatcherRepository {
  Future<List<DispatcherInfo>> listAvailable();
  Future<Map<String, dynamic>> setAvailability(String availability);
  Future<List<Map<String, dynamic>>> myOrders();
  Future<String> generateDeliveryQr(String orderId);
}

class HttpDispatcherRepository implements DispatcherRepository {
  HttpDispatcherRepository(this._api);
  final ApiClient _api;

  @override
  Future<List<DispatcherInfo>> listAvailable() async {
    final res = await _api.get('/api/dispatchers/available');
    final rows = (res['dispatchers'] as List).cast<Map<String, dynamic>>();
    return rows.map(DispatcherInfo.fromJson).toList();
  }

  @override
  Future<Map<String, dynamic>> setAvailability(String availability) async {
    final res = await _api.post('/api/dispatchers/me/availability',
        body: {'availability': availability});
    return Map<String, dynamic>.from(res['dispatcher']);
  }

  @override
  Future<List<Map<String, dynamic>>> myOrders() async {
    final res = await _api.get('/api/dispatchers/orders');
    return (res['orders'] as List).cast<Map<String, dynamic>>();
  }

  @override
  Future<String> generateDeliveryQr(String orderId) async {
    final res = await _api.post('/api/dispatcher/orders/$orderId/delivery-qr');
    return res['qrToken'] as String;
  }
}