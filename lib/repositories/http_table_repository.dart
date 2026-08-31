import '../models/people.dart';
import '../services/api_client.dart';

abstract class TableRepository {
  Future<RestaurantTable?> lookupByToken(String token);
  Future<List<RestaurantTable>> listAllForAdmin();
  Future<RestaurantTable> createForAdmin(String label);
  Future<RestaurantTable> regenerateQr(String id);
  Future<RestaurantTable> setActive(String id, bool isActive);
  Future<bool> emailQr(String id, [String? email]);
}

class HttpTableRepository implements TableRepository {
  HttpTableRepository(this._api);
  final ApiClient _api;

  @override
  Future<RestaurantTable?> lookupByToken(String token) async {
    try {
      final res = await _api.get('/api/tables/lookup/$token');
      final t = Map<String, dynamic>.from(res['table']);
      return RestaurantTable(
        id: t['id'] as String,
        restaurantId: t['restaurantId'] as String,
        label: t['label'] as String,
        qrToken: token,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<RestaurantTable>> listAllForAdmin() async {
    final res = await _api.get('/api/tables/admin');
    final rows = (res['tables'] as List).cast<Map<String, dynamic>>();
    return rows.map((j) {
      return RestaurantTable(
        id: j['id'] as String,
        restaurantId: j['restaurantId'] as String,
        label: j['label'] as String,
        qrToken: j['qrToken'] as String,
        isActive: j['isActive'] as bool? ?? true,
      );
    }).toList();
  }

  @override
  Future<RestaurantTable> createForAdmin(String label) async {
    final res = await _api.post('/api/tables/admin', body: {'label': label});
    final t = Map<String, dynamic>.from(res['table']);
    return RestaurantTable(
      id: t['id'] as String,
      restaurantId: t['restaurantId'] as String,
      label: t['label'] as String,
      qrToken: t['qrToken'] as String,
      isActive: t['isActive'] as bool? ?? true,
    );
  }

  @override
  Future<RestaurantTable> regenerateQr(String id) async {
    final res = await _api.post('/api/tables/admin/$id/regenerate-qr');
    final t = Map<String, dynamic>.from(res['table']);
    return RestaurantTable(
      id: t['id'] as String,
      restaurantId: t['restaurantId'] as String,
      label: t['label'] as String,
      qrToken: t['qrToken'] as String,
      isActive: t['isActive'] as bool? ?? true,
    );
  }

  @override
  Future<RestaurantTable> setActive(String id, bool isActive) async {
    final res = await _api.patch('/api/tables/admin/$id/active', body: {'isActive': isActive});
    final t = Map<String, dynamic>.from(res['table']);
    return RestaurantTable(
      id: t['id'] as String,
      restaurantId: t['restaurantId'] as String,
      label: t['label'] as String,
      qrToken: t['qrToken'] as String,
      isActive: t['isActive'] as bool? ?? true,
    );
  }

  @override
  Future<bool> emailQr(String id, [String? email]) async {
    final res = await _api.post(
      '/api/tables/admin/$id/email-qr',
      body: email != null ? {'email': email} : {},
    );
    return res['ok'] as bool? ?? false;
  }
}