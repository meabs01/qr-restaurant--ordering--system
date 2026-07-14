import '../models/menu_item.dart';
import '../services/api_client.dart';

abstract class MenuRepository {
  Future<List<MenuItem>> listAvailable();
  Future<List<MenuItem>> listAllForAdmin();
  Future<MenuItem> create({
    required String name,
    required double price,
    String? description,
    String? imageUrl,
    String? category,
    bool available = true,
    int stock = 0,
    int lowStockThreshold = 5,
  });
  Future<MenuItem> update(String id, Map<String, dynamic> patch);
  Future<void> delete(String id);
}

class HttpMenuRepository implements MenuRepository {
  HttpMenuRepository(this._api);
  final ApiClient _api;

  Future<List<MenuItem>> _fetch(String path) async {
    final res = await _api.get(path);
    final items = (res['items'] as List).cast<Map<String, dynamic>>();
    return items.map(MenuItem.fromJson).toList();
  }

  @override
  Future<List<MenuItem>> listAvailable() => _fetch('/api/menu');

  @override
  Future<List<MenuItem>> listAllForAdmin() => _fetch('/api/menu/admin');

  @override
  Future<MenuItem> create({
    required String name,
    required double price,
    String? description,
    String? imageUrl,
    String? category,
    bool available = true,
    int stock = 0,
    int lowStockThreshold = 5,
  }) async {
    final res = await _api.post('/api/menu/admin', body: {
      'name': name,
      'price': price,
      if (description != null) 'description': description,
      if (imageUrl != null) 'imageUrl': imageUrl,
      if (category != null) 'category': category,
      'available': available,
      'stock': stock,
      'lowStockThreshold': lowStockThreshold,
    });
    return MenuItem.fromJson(Map<String, dynamic>.from(res['item']));
  }

  @override
  Future<MenuItem> update(String id, Map<String, dynamic> patch) async {
    final res = await _api.patch('/api/menu/admin/$id', body: patch);
    return MenuItem.fromJson(Map<String, dynamic>.from(res['item']));
  }

  @override
  Future<void> delete(String id) async {
    await _api.delete('/api/menu/admin/$id');
  }
}