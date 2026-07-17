import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

import '../config/api_config.dart';
import '../models/order.dart';

/// WebSocket client for live order-status updates (locked-in spec §8).
/// Connects to `ws(s)://host/ws?token=<JWT>`, sends a `subscribe` message
/// for a specific order, and emits [Order] frames whenever the backend
/// pushes an update.
///
/// The customer's tracker screen uses this for instant status flips. The
/// public tracker screen falls back to a plain fetch on every reconnect
/// (self-heal per locked-in spec §2 item 4).
class OrderSocket {
  OrderSocket(this.accessToken);
  final String accessToken;

  WebSocketChannel? _channel;
  final _orderController = StreamController<Order>.broadcast();
  bool _closed = false;
  String? _subscribedOrderId;

  Stream<Order> get orderStream => _orderController.stream;

  void connect() {
    if (_closed) return;
    final base = ApiConfig.baseUrl.replaceFirst('http', 'ws');
    final uri = Uri.parse('$base/ws?token=$accessToken');
    _channel = WebSocketChannel.connect(uri);
    _channel!.stream.listen(
      (msg) {
        try {
          final decoded = jsonDecode(msg as String) as Map<String, dynamic>;
          if (decoded['type'] == 'order' && decoded['order'] != null) {
            final json = Map<String, dynamic>.from(decoded['order']);
            final order = Order.fromJson(json);
            _orderController.add(order);
          } else if (decoded['type'] == 'subscribed' &&
              decoded['orderId'] == _subscribedOrderId) {
            // Confirm subscription; do nothing further.
          }
        } catch (_) {}
      },
      onDone: () {
        // Auto-reconnect with backoff (self-heal).
        if (!_closed) {
          Future.delayed(const Duration(seconds: 2), () {
            if (!_closed) {
              connect();
              if (_subscribedOrderId != null) subscribe(_subscribedOrderId!);
            }
          });
        }
      },
    );
  }

  void subscribe(String orderId) {
    _subscribedOrderId = orderId;
    _channel?.sink.add(jsonEncode({'type': 'subscribe', 'orderId': orderId}));
  }

  void unsubscribe(String orderId) {
    _channel?.sink.add(jsonEncode({'type': 'unsubscribe', 'orderId': orderId}));
    _subscribedOrderId = null;
  }

  void dispose() {
    _closed = true;
    _channel?.sink.close();
    _orderController.close();
  }
}