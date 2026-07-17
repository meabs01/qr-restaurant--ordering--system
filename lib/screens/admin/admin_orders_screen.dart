import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../services/api_client.dart';
import '../../widgets/empty_state.dart';
import '../customer/order_tracker_screen.dart';

/// Admin order queue (GET /api/admin/orders). Pulls the last 100
/// orders; tap a row to open the live tracker (admin can read any order).
/// Rendered as a body inside the AdminDashboard shell (no AppBar here).
class AdminOrdersScreen extends StatefulWidget {
  const AdminOrdersScreen({super.key});
  @override
  State<AdminOrdersScreen> createState() => _AdminOrdersScreenState();
}

class _AdminOrdersScreenState extends State<AdminOrdersScreen> {
  List<Map<String, dynamic>> _orders = const [];
  bool _loading = true;
  String? _error;
  String _typeFilter = 'all';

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
      final res = await context.read<ApiClient>().get('/api/admin/orders');
      _orders = (res['orders'] as List).cast<Map<String, dynamic>>();
    } catch (e) {
      _error = e.toString();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<Map<String, dynamic>> get _filtered => _typeFilter == 'all'
      ? _orders
      : _orders.where((o) => (o['orderType'] as String?) == _typeFilter).toList();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F9),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(
              children: [
                Text('Orders',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textDark,
                    )),
                const Spacer(),
                Text('${_orders.length}',
                    style: const TextStyle(color: AppColors.textLight)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'all', label: Text('All')),
                ButtonSegment(value: 'in_restaurant', label: Text('In-store')),
                ButtonSegment(value: 'remote', label: Text('Delivery')),
              ],
              selected: {_typeFilter},
              onSelectionChanged: (s) =>
                  setState(() => _typeFilter = s.first),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: _loading && _orders.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null && _orders.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(_error!, textAlign: TextAlign.center),
                              const SizedBox(height: 8),
                              FilledButton(
                                  onPressed: _load, child: const Text('Retry')),
                            ],
                          ),
                        )
                      : _filtered.isEmpty
                          ? ListView(
                              children: const [
                                SizedBox(height: 60),
                                EmptyState(
                                  icon: Icons.receipt_long_outlined,
                                  title: 'No orders yet',
                                  subtitle:
                                      'Orders customers place will show up here in real time.',
                                ),
                              ],
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.all(16),
                              itemCount: _filtered.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (_, i) =>
                                  _OrderTile(order: _filtered[i]),
                            ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderTile extends StatelessWidget {
  const _OrderTile({required this.order});
  final Map<String, dynamic> order;

  @override
  Widget build(BuildContext context) {
    final type = order['orderType'] as String? ?? 'in_restaurant';
    final tracker = order['trackerCode'] as String? ?? '—';
    final status = order['status'] as String? ?? 'placed';
    final customer = order['customerName'] as String? ?? '—';
    final phone = order['customerPhone'] as String? ?? '';
    final total = order['total'];
    final tableLabel = order['tableLabel'] as String?;
    final waiterName = order['waiterName'] as String?;
    final dispatcherName = order['dispatcherName'] as String?;

    return Card(
      child: ListTile(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => OrderTrackerScreen(orderId: order['id'] as String),
        )),
        leading: Icon(type == 'remote' ? Icons.delivery_dining : Icons.restaurant),
        title: Text(tracker,
            style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 2),
            Text('$customer${phone.isEmpty ? '' : ' • $phone'}'),
            if (tableLabel != null) Text('Table: $tableLabel'),
            if (waiterName != null) Text('Waiter: $waiterName'),
            if (dispatcherName != null) Text('Dispatcher: $dispatcherName'),
          ],
        ),
        isThreeLine: true,
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.orange.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(status,
                  style: const TextStyle(fontSize: 11, color: Colors.orange)),
            ),
            const SizedBox(height: 4),
            Text(total == null ? '—' : '₦$total',
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}