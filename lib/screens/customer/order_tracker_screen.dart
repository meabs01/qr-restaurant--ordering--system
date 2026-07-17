import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../models/order.dart';
import '../../providers/auth_provider.dart';
import '../../repositories/http_order_lookup_repository.dart';
import '../../services/order_socket.dart';

/// Live, self-healing customer order tracker. Authenticated users receive
/// socket updates; public viewers poll. Pull-to-refresh remains available.
class OrderTrackerScreen extends StatefulWidget {
  const OrderTrackerScreen({
    super.key,
    required this.orderId,
    this.publicMode = false,
    this.trackerCode,
  });

  final String orderId;
  final bool publicMode;
  final String? trackerCode;

  @override
  State<OrderTrackerScreen> createState() => _OrderTrackerScreenState();
}

class _OrderTrackerScreenState extends State<OrderTrackerScreen> {
  Order? _order;
  bool _loading = true;
  String? _error;
  OrderSocket? _socket;
  StreamSubscription<Order>? _sub;
  Timer? _poll;
  bool _live = false;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    await _refresh();
    _connectSocket();
  }

  Future<void> _refresh() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = context.read<HttpOrderLookupRepository>();
      final order = widget.publicMode && widget.trackerCode != null
          ? await repo.trackByCode(widget.trackerCode!)
          : await repo.getById(widget.orderId);
      if (!mounted) return;
      setState(() {
        _order = order;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _connectSocket() async {
    if (widget.publicMode) {
      _startPoll();
      return;
    }
    final auth = context.read<AuthProvider>();
    final accessToken = await auth.storage.readAccessToken();
    if (accessToken == null) {
      _startPoll();
      return;
    }
    _socket = OrderSocket(accessToken)..connect();
    _socket!.subscribe(widget.orderId);
    if (mounted) setState(() => _live = true);
    _sub = _socket!.orderStream.listen((order) {
      if (!mounted) return;
      setState(() => _order = order);
    });
  }

  void _startPoll() {
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 5), (_) => _refresh());
  }

  Future<void> _copy(String label, String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$label copied')));
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _socket?.dispose();
    _poll?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final order = _order;
    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F9),
      appBar: AppBar(title: Text(widget.publicMode ? 'Track order' : 'Your order')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!, textAlign: TextAlign.center),
                      const SizedBox(height: 8),
                      FilledButton(onPressed: _refresh, child: const Text('Retry')),
                    ],
                  ),
                )
              : order == null
                  ? const Center(child: Text('Order not found.'))
                  : RefreshIndicator(
                      onRefresh: _refresh,
                      child: ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          _OrderInfoCard(order: order, live: _live, onCopy: _copy),
                          const SizedBox(height: 16),
                          const Text('Order progress',
                              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                          const SizedBox(height: 10),
                          Card(child: Padding(padding: const EdgeInsets.all(16), child: _Stepper(order: order))),
                        ],
                      ),
                    ),
    );
  }
}

class _OrderInfoCard extends StatelessWidget {
  const _OrderInfoCard({required this.order, required this.live, required this.onCopy});
  final Order order;
  final bool live;
  final Future<void> Function(String label, String value) onCopy;

  @override
  Widget build(BuildContext context) => Card(
        color: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.receipt_long_outlined, color: AppColors.primary),
                  const SizedBox(width: 8),
                  const Expanded(child: Text('Order information', style: TextStyle(fontWeight: FontWeight.w800))),
                  _LiveBadge(live: live),
                ],
              ),
              const Divider(height: 24),
              _InfoCopyRow(label: 'Tracker', value: order.trackerCode, onCopy: () => onCopy('Tracker', order.trackerCode)),
              _InfoCopyRow(label: 'Order ID', value: order.id, onCopy: () => onCopy('Order ID', order.id)),
              _InfoRow(label: 'Type', value: order.orderType.label),
              if (order.tableLabel != null) _InfoRow(label: 'Table', value: order.tableLabel!),
              if (order.deliveryAddress != null) _InfoRow(label: 'Deliver to', value: order.deliveryAddress!),
              _InfoRow(label: 'Total', value: '₦${order.total.toStringAsFixed(2)}', bold: true),
            ],
          ),
        ),
      );
}

class _LiveBadge extends StatelessWidget {
  const _LiveBadge({required this.live});
  final bool live;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: (live ? Colors.green : Colors.grey).withValues(alpha: .12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.circle, size: 8, color: live ? Colors.green : Colors.grey),
            const SizedBox(width: 4),
            Text(live ? 'Live' : 'Updating', style: TextStyle(fontSize: 11, color: live ? Colors.green : Colors.grey)),
          ],
        ),
      );
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value, this.bold = false});
  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            SizedBox(width: 78, child: Text(label, style: const TextStyle(color: AppColors.textLight))),
            Expanded(child: Text(value, style: TextStyle(fontWeight: bold ? FontWeight.bold : null))),
          ],
        ),
      );
}

class _InfoCopyRow extends StatelessWidget {
  const _InfoCopyRow({required this.label, required this.value, required this.onCopy});
  final String label;
  final String value;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          SizedBox(width: 78, child: Text(label, style: const TextStyle(color: AppColors.textLight))),
          Expanded(child: SelectableText(value, maxLines: 1)),
          IconButton(tooltip: 'Copy $label', icon: const Icon(Icons.copy_outlined, size: 18), onPressed: onCopy),
        ],
      );
}

class _Stepper extends StatelessWidget {
  const _Stepper({required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) {
    final steps = OrderStatus.flowSteps(order.orderType);
    final currentIndex = steps.indexOf(order.status);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int i = 0; i < steps.length; i++)
          _StepRow(
            status: steps[i],
            done: i < currentIndex,
            current: i == currentIndex,
            isLast: i == steps.length - 1,
          ),
        if (order.status == OrderStatus.cancelled)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Row(
              children: [
                Icon(Icons.cancel, color: Colors.red),
                SizedBox(width: 8),
                Text('Order cancelled', style: TextStyle(color: Colors.red, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
      ],
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({required this.status, required this.done, required this.current, required this.isLast});
  final OrderStatus status;
  final bool done;
  final bool current;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final color = done ? Colors.green : current ? AppColors.primary : Colors.grey.shade400;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(shape: BoxShape.circle, color: color),
              child: done
                  ? const Icon(Icons.check, color: Colors.white, size: 18)
                  : current
                      ? const Icon(Icons.circle, color: Colors.white, size: 9)
                      : null,
            ),
            if (!isLast) Container(width: 2, height: 42, color: done ? Colors.green : Colors.grey.shade300),
          ],
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: current
                ? Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: .12), borderRadius: BorderRadius.circular(8)),
                    child: Text(status.label, style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w800)),
                  )
                : Text(status.label, style: TextStyle(fontWeight: done ? FontWeight.w600 : FontWeight.normal, color: done ? Colors.black87 : Colors.grey)),
          ),
        ),
      ],
    );
  }
}
