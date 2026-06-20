import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/menu_item.dart';

abstract class MenuRepository {
  Future<List<MenuItem>> getMenuItems(String restaurantId);
  Future<MenuItem> createMenuItem(MenuItem item);
  Future<MenuItem> updateMenuItem(MenuItem item);
  Future<void> deleteMenuItem(String itemId);
}

class SupabaseMenuRepository implements MenuRepository {
  SupabaseMenuRepository(this._client);

  final SupabaseClient? _client;

  // Local state for Demo Mock Mode
  final List<MenuItem> _mockItems = [
    const MenuItem(
      id: 'item-1',
      restaurantId: 'mock-restaurant-id',
      name: 'Cheeseburger',
      description: 'Juicy beef patty, melted cheddar, lettuce, tomato, pickles, secret sauce',
      price: 8.99,
      currency: 'USD',
      imageUrl: 'https://images.unsplash.com/photo-1568901346375-23c9450c58cd?auto=format&fit=crop&w=300&q=80',
      category: 'Mains',
      isAvailable: true,
      sortOrder: 0,
    ),
    const MenuItem(
      id: 'item-2',
      restaurantId: 'mock-restaurant-id',
      name: 'Margherita Pizza',
      description: 'Classic tomato sauce, fresh mozzarella, fresh basil, extra virgin olive oil',
      price: 10.99,
      currency: 'USD',
      imageUrl: 'https://images.unsplash.com/photo-1513104890138-7c749659a591?auto=format&fit=crop&w=300&q=80',
      category: 'Mains',
      isAvailable: true,
      sortOrder: 1,
    ),
    const MenuItem(
      id: 'item-3',
      restaurantId: 'mock-restaurant-id',
      name: 'Chicken Wings',
      description: 'Crispy chicken wings tossed in spicy buffalo sauce, served with blue cheese dressing',
      price: 6.50,
      currency: 'USD',
      imageUrl: 'https://images.unsplash.com/photo-1527477396000-e27163b481c2?auto=format&fit=crop&w=300&q=80',
      category: 'Starters',
      isAvailable: true,
      sortOrder: 2,
    ),
    const MenuItem(
      id: 'item-4',
      restaurantId: 'mock-restaurant-id',
      name: 'Caesar Salad',
      description: 'Crisp romaine lettuce, garlic croutons, parmesan cheese, classic creamy caesar dressing',
      price: 7.25,
      currency: 'USD',
      imageUrl: 'https://images.unsplash.com/photo-1550304943-4f24f54ddde9?auto=format&fit=crop&w=300&q=80',
      category: 'Starters',
      isAvailable: true,
      sortOrder: 3,
    ),
    const MenuItem(
      id: 'item-5',
      restaurantId: 'mock-restaurant-id',
      name: 'Chocolate Brownie',
      description: 'Warm fudge brownie topped with vanilla ice cream, hot chocolate drizzle',
      price: 5.99,
      currency: 'USD',
      imageUrl: 'https://images.unsplash.com/photo-1606313564200-e75d5e30476c?auto=format&fit=crop&w=300&q=80',
      category: 'Recommended',
      isAvailable: true,
      sortOrder: 4,
    ),
    const MenuItem(
      id: 'item-6',
      restaurantId: 'mock-restaurant-id',
      name: 'Craft Beer',
      description: 'Locally brewed IPA with citrus notes and a crisp, refreshing finish',
      price: 5.00,
      currency: 'USD',
      imageUrl: 'https://images.unsplash.com/photo-1532634922-8fe0b757b1ee?auto=format&fit=crop&w=300&q=80',
      category: 'Drinks',
      isAvailable: true,
      sortOrder: 5,
    ),
    const MenuItem(
      id: 'item-7',
      restaurantId: 'mock-restaurant-id',
      name: 'Coca-Cola',
      description: 'Chilled classic refreshing soda',
      price: 2.50,
      currency: 'USD',
      imageUrl: 'https://images.unsplash.com/photo-1622483767028-3f66f32aef97?auto=format&fit=crop&w=300&q=80',
      category: 'Drinks',
      isAvailable: true,
      sortOrder: 6,
    ),
  ];

  @override
  Future<List<MenuItem>> getMenuItems(String restaurantId) async {
    final client = _client;
    if (client == null || restaurantId.startsWith('mock-')) {
      await Future.delayed(const Duration(milliseconds: 300));
      return List.from(_mockItems);
    }

    try {
      final response = await client
          .from('menu_items')
          .select()
          .eq('restaurant_id', restaurantId)
          .order('sort_order', ascending: true);

      return (response as List)
          .map((data) => MenuItem.fromJson(Map<String, dynamic>.from(data)))
          .toList();
    } catch (e) {
      throw Exception('Failed to load menu items: ${e.toString()}');
    }
  }

  @override
  Future<MenuItem> createMenuItem(MenuItem item) async {
    final client = _client;
    if (client == null || item.restaurantId.startsWith('mock-')) {
      await Future.delayed(const Duration(milliseconds: 300));
      final newItem = item.copyWith(id: 'item-${DateTime.now().millisecondsSinceEpoch}');
      _mockItems.add(newItem);
      return newItem;
    }

    try {
      final response = await client
          .from('menu_items')
          .insert(item.toJson())
          .select()
          .single();
      return MenuItem.fromJson(Map<String, dynamic>.from(response));
    } catch (e) {
      throw Exception('Failed to create menu item: ${e.toString()}');
    }
  }

  @override
  Future<MenuItem> updateMenuItem(MenuItem item) async {
    final client = _client;
    if (client == null || item.restaurantId.startsWith('mock-')) {
      await Future.delayed(const Duration(milliseconds: 300));
      final index = _mockItems.indexWhere((x) => x.id == item.id);
      if (index != -1) {
        _mockItems[index] = item;
      }
      return item;
    }

    try {
      final response = await client
          .from('menu_items')
          .update(item.toJson())
          .eq('id', item.id)
          .select()
          .single();
      return MenuItem.fromJson(Map<String, dynamic>.from(response));
    } catch (e) {
      throw Exception('Failed to update menu item: ${e.toString()}');
    }
  }

  @override
  Future<void> deleteMenuItem(String itemId) async {
    final client = _client;
    if (client == null || itemId.startsWith('item-')) {
      await Future.delayed(const Duration(milliseconds: 200));
      _mockItems.removeWhere((x) => x.id == itemId);
      return;
    }

    try {
      await client.from('menu_items').delete().eq('id', itemId);
    } catch (e) {
      throw Exception('Failed to delete menu item: ${e.toString()}');
    }
  }
}
