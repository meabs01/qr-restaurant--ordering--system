import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/order.dart';
import '../../models/user_role.dart';
import '../../providers/auth_provider.dart';
import '../../providers/order_provider.dart';
import '../../providers/waiter_provider.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/primary_button.dart';
import 'waiter_scanner_screen.dart';

class WaiterHomeScreen extends StatefulWidget {
  const WaiterHomeScreen({super.key});

  @override
  State<WaiterHomeScreen> createState() => _WaiterHomeScreenState();
}

class _WaiterHomeScreenState extends State<WaiterHomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<WaiterOrderProvider>().load();
    });
  }

  Future<void> _setStatus(String status) async {
    final user = context.read<AuthProvider>().user;
    if (user == null) return;
    final waiterProvider = context.read<WaiterProvider>();
    final authProvider = context.read<AuthProvider>();
    await waiterProvider.setMyStatus(user.id, status);
    await authProvider.api.restoreSession();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final orders = context.watch<WaiterOrderProvider>();
    final isFree = user?.waiterStatus == WaiterStatus.free;
    final isOffline = user?.waiterStatus == WaiterStatus.offline;

    return Scaffold(
      appBar: AppBar(
        title: const BrandMark(size: 34),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Logout',
            icon: const Icon(Icons.logout),
            onPressed: context.read<AuthProvider>().logout,
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            color: Theme.of(context).colorScheme.primaryContainer,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user?.fullName ?? 'Waiter',
                          style: Theme.of(context).textTheme.titleMedium),
                      Text('Status: ${user?.waiterStatus?.name ?? 'offline'}'),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Free',
                  icon: Icon(
                    Icons.check_circle,
                    color: isFree ? Colors.green : Colors.grey,
                  ),
                  onPressed: () => _setStatus('free'),
                ),
                IconButton(
                  tooltip: 'Offline',
                  icon: Icon(
                    Icons.do_not_disturb_on,
                    color: isOffline ? Colors.red : Colors.grey,
                  ),
                  onPressed: () => _setStatus('offline'),
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: orders.load,
              child: orders.isLoading && orders.orders.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : orders.orders.isEmpty
                      ? ListView(
                          children: const [
                            SizedBox(height: 40),
                            EmptyState(
                              icon: Icons.room_service_outlined,
                              title: 'No assigned orders',
                              subtitle: 'New table orders assigned to you will appear here.',
                            ),
                          ],
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: orders.orders.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (_, i) => _OrderCard(order: orders.orders[i]),
                        ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: PrimaryButton(
              text: 'Scan customer payment QR',
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const WaiterScannerScreen(),
              )),
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) {
    final provider = context.read<WaiterOrderProvider>();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    order.tableLabel != null
                        ? '${order.tableLabel} • ${order.trackerCode}'
                        : order.trackerCode,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                _StatusPill(status: order.status),
              ],
            ),
            const SizedBox(height: 8),
            for (final i in order.items)
              Text('${i.quantity} × ${i.name}'),
            const SizedBox(height: 8),
            Text('Total: ₦${order.total.toStringAsFixed(2)}'),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _actionsForStatus(context, provider),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _actionsForStatus(BuildContext context, WaiterOrderProvider provider) {
    final actions = <Widget>[];
    switch (order.status) {
      case OrderStatus.placed:
        actions.add(_ActionButton(
          label: 'Mark preparing',
          onTap: () => provider.updateStatus(order.id, OrderStatus.preparing),
        ));
      case OrderStatus.paymentConfirmed:
        actions.add(_ActionButton(
          label: 'Mark preparing',
          onTap: () => provider.updateStatus(order.id, OrderStatus.preparing),
        ));
      case OrderStatus.preparing:
        actions.add(_ActionButton(
          label: 'Mark ready',
          onTap: () => provider.updateStatus(order.id, OrderStatus.ready),
        ));
      case OrderStatus.ready:
        actions.add(_ActionButton(
          label: 'Mark served',
          onTap: () => provider.updateStatus(order.id, OrderStatus.served),
        ));
      case OrderStatus.served:
        actions.add(_ActionButton(
          label: 'Mark complete',
          onTap: () => provider.updateStatus(order.id, OrderStatus.completed),
        ));
      case OrderStatus.dispatched:
      case OrderStatus.outForDelivery:
      case OrderStatus.delivered:
      case OrderStatus.completed:
      case OrderStatus.cancelled:
        break;
    }
    return actions;
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.label, required this.onTap});
  final String label;
  final Future<void> Function() onTap;

  @override
  Widget build(BuildContext context) {
    return FilledButton(onPressed: () => onTap(), child: Text(label));
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});
  final OrderStatus status;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(status.label, style: Theme.of(context).textTheme.labelSmall),
    );
  }
}