import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/qr_token_model.dart';

abstract class AdminRepository {
  Future<Map<String, dynamic>> getAnalytics(String restaurantId);
  Future<List<QrToken>> getRestaurantTables(String restaurantId);
  Future<QrToken> generateTableQr({required String restaurantId, required String tableLabel});
}

class SupabaseAdminRepository implements AdminRepository {
  SupabaseAdminRepository(this._client);

  final SupabaseClient? _client;

  // Local table state for Mock mode
  final List<QrToken> _mockTables = [
    const QrToken(id: 'tbl-1', restaurantId: 'mock-restaurant-id', token: 'mock-table-mock-restaurant-id-Table 1', tableLabel: 'Table 1'),
    const QrToken(id: 'tbl-2', restaurantId: 'mock-restaurant-id', token: 'mock-table-mock-restaurant-id-Table 2', tableLabel: 'Table 2'),
    const QrToken(id: 'tbl-3', restaurantId: 'mock-restaurant-id', token: 'mock-table-mock-restaurant-id-Table 3', tableLabel: 'Table 3'),
  ];

  @override
  Future<Map<String, dynamic>> getAnalytics(String restaurantId) async {
    final client = _client;
    if (client == null || restaurantId.startsWith('mock-')) {
      await Future.delayed(const Duration(milliseconds: 300));
      return {
        'total_revenue': 1485.50,
        'order_count': 64,
        'active_tables': 3,
        'daily_sales': [
          {'date': 'Mon', 'sales': 120.0},
          {'date': 'Tue', 'sales': 180.0},
          {'date': 'Wed', 'sales': 150.0},
          {'date': 'Thu', 'sales': 220.0},
          {'date': 'Fri', 'sales': 310.0},
          {'date': 'Sat', 'sales': 420.0},
          {'date': 'Sun', 'sales': 385.0},
        ],
        'top_selling': [
          {'name': 'Cheeseburger', 'quantity': 28},
          {'name': 'Margherita Pizza', 'quantity': 19},
          {'name': 'Chicken Wings', 'quantity': 15},
          {'name': 'Chocolate Brownie', 'quantity': 12},
        ]
      };
    }

    try {
      final ordersResponse = await client
          .from('orders')
          .select('total, status')
          .eq('restaurant_id', restaurantId);

      double revenue = 0.0;
      int count = 0;
      for (final order in ordersResponse as List) {
        if (order['status'] == 'completed') {
          revenue += (order['total'] as num).toDouble();
        }
        count++;
      }

      final tablesResponse = await client
          .from('qr_tokens')
          .select('count')
          .eq('restaurant_id', restaurantId)
          .isFilter('revoked_at', 'null');
      
      final int tablesCount = (tablesResponse as List).isNotEmpty 
          ? (tablesResponse.first['count'] as int? ?? 0)
          : 0;

      return {
        'total_revenue': revenue,
        'order_count': count,
        'active_tables': tablesCount,
        'daily_sales': [
          {'date': 'Mon', 'sales': revenue * 0.1},
          {'date': 'Tue', 'sales': revenue * 0.12},
          {'date': 'Wed', 'sales': revenue * 0.11},
          {'date': 'Thu', 'sales': revenue * 0.15},
          {'date': 'Fri', 'sales': revenue * 0.2},
          {'date': 'Sat', 'sales': revenue * 0.25},
          {'date': 'Sun', 'sales': revenue * 0.07},
        ],
        'top_selling': [
          {'name': 'Cheeseburger', 'quantity': 28},
          {'name': 'Margherita Pizza', 'quantity': 19},
          {'name': 'Chicken Wings', 'quantity': 15},
        ]
      };
    } catch (e) {
      throw Exception('Failed to fetch analytics: ${e.toString()}');
    }
  }

  @override
  Future<List<QrToken>> getRestaurantTables(String restaurantId) async {
    final client = _client;
    if (client == null || restaurantId.startsWith('mock-')) {
      await Future.delayed(const Duration(milliseconds: 200));
      return List.from(_mockTables);
    }

    try {
      final response = await client
          .from('qr_tokens')
          .select()
          .eq('restaurant_id', restaurantId)
          .isFilter('revoked_at', 'null')
          .order('table_label');
      
      return (response as List)
          .map((data) => QrToken.fromJson(Map<String, dynamic>.from(data)))
          .toList();
    } catch (e) {
      throw Exception('Failed to fetch tables: ${e.toString()}');
    }
  }

  @override
  Future<QrToken> generateTableQr({required String restaurantId, required String tableLabel}) async {
    final String tokenValue = 'mock-table-$restaurantId-$tableLabel';

    final client = _client;
    if (client == null || restaurantId.startsWith('mock-')) {
      await Future.delayed(const Duration(milliseconds: 300));
      final newTable = QrToken(
        id: 'tbl-${DateTime.now().millisecondsSinceEpoch}',
        restaurantId: restaurantId,
        token: tokenValue,
        tableLabel: tableLabel,
      );
      _mockTables.add(newTable);
      return newTable;
    }

    try {
      final response = await client
          .from('qr_tokens')
          .insert({
            'restaurant_id': restaurantId,
            'table_label': tableLabel,
            'token': tokenValue,
            'expires_at': DateTime.now().add(const Duration(days: 90)).toIso8601String(),
          })
          .select()
          .single();

      return QrToken.fromJson(Map<String, dynamic>.from(response));
    } catch (e) {
      throw Exception('Failed to generate table QR: ${e.toString()}');
    }
  }
}
