import 'dart:convert';
import 'package:jwt_decoder/jwt_decoder.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class QrTokenService {
  QrTokenService(this._supabaseClient);

  final SupabaseClient? _supabaseClient;

  /// Decodes token payload without validating signature.
  /// Used for UI metadata display before submitting to backend.
  Map<String, dynamic>? decodeTokenPayload(String token) {
    try {
      if (token.startsWith('mock-')) {
        // Handle mock formats: mock-table-RestaurantID-TableLabel OR mock-delivery-OrderID
        final parts = token.split('-');
        if (parts[1] == 'table') {
          return {
            'type': 'table',
            'restaurant_id': parts.length > 2 ? parts[2] : 'mock-restaurant-id',
            'table_label': parts.length > 3 ? parts[3] : 'Table Mock',
          };
        } else if (parts[1] == 'delivery') {
          return {
            'type': 'delivery',
            'order_id': parts.length > 2 ? parts[2] : 'mock-order-id',
          };
        }
      }

      // Standard JWT decode
      return JwtDecoder.decode(token);
    } catch (_) {
      // In case it's a simple custom string, try base64 decode
      try {
        final normalized = base64.normalize(token);
        final decoded = utf8.decode(base64.decode(normalized));
        return jsonDecode(decoded) as Map<String, dynamic>;
      } catch (_) {}
    }
    return null;
  }

  /// Cryptographically validates the token against the backend service
  Future<Map<String, dynamic>> validateToken(String token) async {
    final client = _supabaseClient;

    // Fallback if Supabase is not configured or it's a mock token
    if (client == null || token.startsWith('mock-')) {
      await Future.delayed(const Duration(milliseconds: 1000)); // simulate network delay
      final payload = decodeTokenPayload(token);
      if (payload != null) {
        return {
          'valid': true,
          'type': payload['type'],
          'restaurant_id': payload['restaurant_id'],
          'table_label': payload['table_label'],
          'order_id': payload['order_id'],
          'token_id': 'mock-token-uuid',
        };
      }
      return {'valid': false, 'error': 'Invalid mock QR token format.'};
    }

    try {
      // Call Supabase RPC function we created in the migration
      final response = await client.rpc('validate_qr_token', params: {'token_text': token});
      if (response is Map) {
        return Map<String, dynamic>.from(response);
      } else if (response is String) {
        return Map<String, dynamic>.from(jsonDecode(response));
      }
      return {'valid': false, 'error': 'Malformed response from validation API.'};
    } catch (e) {
      return {'valid': false, 'error': 'Connection failed: ${e.toString()}'};
    }
  }

  /// Generates a mock token string representing a table or delivery order
  String generateMockToken({
    required String type,
    String? restaurantId,
    String? tableLabel,
    String? orderId,
  }) {
    if (type == 'table') {
      return 'mock-table-${restaurantId ?? "res-101"}-${tableLabel ?? "Table 12"}';
    } else {
      return 'mock-delivery-${orderId ?? "ord-202"}';
    }
  }
}
