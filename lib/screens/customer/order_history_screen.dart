import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/order.dart';
import '../../repositories/http_order_lookup_repository.dart';
import '../../widgets/empty_state.dart';
import 'order_tracker_screen.dart';
import 'receipt_screen.dart';

/// Customer's own orders (GET /api/orders/mine). Newest first. Each row links
/// to the live tracker and, once paid, to the downloadable receipt.
///
/// When [embedded] is true the screen is rendered as a tab inside the
/// customer shell and omits its own Scaffold chrome.
class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({super.key, this.embedded = false});
  final bool embedded;
  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  List<Order> _orders = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _orders = await context.read<HttpOrderLookupRepository>().listMine();
    } catch (e) {
      _error = e.toString();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Confirm, then cancel an order that's still in `placed` / `payment_confirmed`.
  Future<void> _confirmCancel(Order order) async {
    final repo = context.read<HttpOrderLookupRepository>();
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Cancel order?'),
        content: Text(
            'Cancel order ${order.trackerCode}? The kitchen will be notified and this can\'t be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Keep order')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Cancel order'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await repo.cancel(order.id);
      messenger.showSnackBar(const SnackBar(content: Text('Order cancelled.')));
      await _load();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final content = RefreshIndicator(
      onRefresh: _load,
      child: _loading && _orders.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : _error != null && _orders.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      FilledButton(onPressed: _load, child: const Text('Retry')),
                    ],
                  ),
                )
              : _orders.isEmpty
                  ? ListView(children: const [
                      SizedBox(height: 48),
                      EmptyState(
                        icon: Icons.receipt_long_outlined,
                        title: 'No orders yet',
                        subtitle:
                            'Your placed orders and live status updates will appear here.',
                      ),
                    ])
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: _orders.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, i) => _OrderCard(
                        order: _orders[i],
                        onCancel: () => _confirmCancel(_orders[i]),
                      ),
                    ),
    );
    if (widget.embedded) {
      return Material(color: const Color(0xFFF6F7F9), child: content);
    }
    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F9),
      appBar: AppBar(title: const Text('My orders')),
      body: content,
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.onCancel});
  final Order order;
  final VoidCallback onCancel;

  bool get _cancellable =>
      order.status == OrderStatus.placed ||
      order.status == OrderStatus.paymentConfirmed;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  order.orderType == OrderType.remote
                      ? Icons.delivery_dining
                      : Icons.restaurant,
                  size: 20,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    order.trackerCode,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1),
                  ),
                ),
                _StatusPill(status: order.status),
              ],
            ),
            const SizedBox(height: 6),
            Text(order.orderType.label),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${order.items.length} item${order.items.length == 1 ? '' : 's'}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                Text('₦${order.total.toStringAsFixed(2)}',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.track_changes, size: 18),
                    label: const Text('Track'),
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => OrderTrackerScreen(orderId: order.id),
                    )),
                  ),
                ),
                if (order.receiptToken != null) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      icon: const Icon(Icons.receipt, size: 18),
                      label: const Text('Receipt'),
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => ReceiptScreen(order: order),
                      )),
                    ),
                  ),
                ],
              ],
            ),
            if (_cancellable)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: onCancel,
                  icon: const Icon(Icons.cancel_outlined, size: 18),
                  label: const Text('Cancel order'),
                  style: TextButton.styleFrom(foregroundColor: Colors.red),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});
  final OrderStatus status;

  Color _color() => switch (status) {
        OrderStatus.cancelled => Colors.red,
        OrderStatus.completed => Colors.green,
        OrderStatus.delivered => Colors.green,
        OrderStatus.served => Colors.green,
        _ => Colors.orange,
      };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: _color().withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _color().withValues(alpha: 0.4)),
      ),
      child: Text(status.label, style: TextStyle(color: _color(), fontSize: 12)),
    );
  }
}
