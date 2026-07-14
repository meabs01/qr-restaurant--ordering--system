import '../models/restaurant.dart';
import '../services/api_client.dart';
import 'contracts.dart';

class HttpRestaurantRepository implements RestaurantRepository {
  HttpRestaurantRepository(this._api);
  final ApiClient _api;

  static Restaurant _fromJson(Map<String, dynamic> json) => Restaurant.fromJson(json);

  @override
  Future<Restaurant> getSingle() async {
    final res = await _api.get('/api/restaurant');
    return _fromJson(Map<String, dynamic>.from(res['restaurant']));
  }

  @override
  Future<Restaurant> regenerateMenuQrToken() async {
    final res = await _api.post('/api/restaurant/menu-qr/regenerate');
    return _fromJson(Map<String, dynamic>.from(res['restaurant']));
  }
}