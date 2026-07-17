import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../models/user_role.dart';
import '../../providers/auth_provider.dart';
import '../../repositories/http_dispatcher_repository.dart';
import '../../repositories/http_remote_order_repository.dart';
import '../../models/order.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/melodian_toast.dart';
import '../customer/order_tracker_screen.dart';

/// Dispatcher home. Three concerns:
///   1. Availability toggle (available / busy / offline) — controls whether
///      customers see them in the picker.
///   2. Assigned orders queue (those in payment_confirmed / preparing /
///      dispatched / out_for_delivery). Tapping an order opens the tracker.
///   3. Status transitions + delivery-QR generation (one-time token shown to
///      the customer on handoff, scanned by them to mark `delivered`).
class DispatchAgentHomeScreen extends StatefulWidget {
  const DispatchAgentHomeScreen({super.key});

  @override
  State<DispatchAgentHomeScreen> createState() => _DispatchAgentHomeScreenState();
}

class _DispatchAgentHomeScreenState extends State<DispatchAgentHomeScreen> {
  List<Map<String, dynamic>> _orders = const [];
  bool _loading = true;
  String? _error;
  bool _setting = false;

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
      _orders = await context.read<HttpDispatcherRepository>().myOrders();
    } catch (e) {
      _error = e.toString();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _setAvailability(String availability) async {
    if (_setting) return;
    setState(() => _setting = true);
    final auth = context.read<AuthProvider>();
    try {
      await context.read<HttpDispatcherRepository>().setAvailability(availability);
      // Refresh the AuthProvider user so the header reflects the new state.
      await auth.api.restoreSession();
      if (mounted) {
        showMelodianToast(context, 'Status set to $availability',
            type: ToastType.success);
      }
    } catch (e) {
      if (mounted) _showError(e.toString());
    } finally {
      if (mounted) setState(() => _setting = false);
    }
  }

  Future<void> _transition(String orderId, OrderStatus next) async {
    try {
      await context.read<HttpRemoteOrderRepository>().setStatus(orderId, next);
      if (!mounted) return;
      await _load();
    } catch (e) {
      if (mounted) _showError(e.toString());
    }
  }

  Future<void> _showDeliveryQr(String orderId) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final token =
          await context.read<HttpDispatcherRepository>().generateDeliveryQr(orderId);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (_) => _DeliveryQrDialog(orderId: orderId, token: token),
      );
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  void _showError(String msg) {
    showMelodianToast(context, msg, type: ToastType.error);
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final availability = user?.dispatcherAvailability ?? DispatcherAvailability.offline;
    final isOnline = availability == DispatcherAvailability.available;

    return Scaffold(
      appBar: AppBar(
        title: const BrandMark(size: 34),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: _load,
          ),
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
            width: double.infinity,
            color: Theme.of(context).colorScheme.primaryContainer,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(user?.fullName ?? 'Dispatcher',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(
                    'Vehicle: ${user?.vehicleType?.name ?? '—'} • Status: ${availability.name}'),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'available', icon: Icon(Icons.check_circle), label: Text('Online')),
                    ButtonSegment(value: 'busy', icon: Icon(Icons.schedule), label: Text('Busy')),
                    ButtonSegment(value: 'offline', icon: Icon(Icons.do_disturb), label: Text('Offline')),
                  ],
                  selected: {availability.name},
                  onSelectionChanged: _setting
                      ? null
                      : (s) => _setAvailability(s.first),
                ),
                if (!isOnline)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'Customers can only pick dispatchers who are online.',
                      style: TextStyle(fontStyle: FontStyle.italic),
                    ),
                  ),
              ],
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
                              FilledButton(onPressed: _load, child: const Text('Retry')),
                            ],
                          ),
                        )
                      : _orders.isEmpty
                          ? ListView(children: const [
                              SizedBox(height: 40),
                              EmptyState(
                                icon: Icons.delivery_dining_outlined,
                                title: 'No assigned deliveries',
                                subtitle:
                                    'Paid delivery orders assigned to you will appear here.',
                              ),
                            ])
                          : ListView.separated(
                              padding: const EdgeInsets.all(16),
                              itemCount: _orders.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 8),
                              itemBuilder: (_, i) => _OrderCard(
                                order: _orders[i],
                                onTrack: () => Navigator.of(context).push(MaterialPageRoute(
                                  builder: (_) => OrderTrackerScreen(
                                    orderId: _orders[i]['id'] as String,
                                  ),
                                )),
                                onAction: (status) =>
                                    _transition(_orders[i]['id'] as String, status),
                                onDeliveryQr: () =>
                                    _showDeliveryQr(_orders[i]['id'] as String),
                              ),
                            ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.order,
    required this.onTrack,
    required this.onAction,
    required this.onDeliveryQr,
  });

  final Map<String, dynamic> order;
  final VoidCallback onTrack;
  final void Function(OrderStatus status) onAction;
  final VoidCallback onDeliveryQr;

  String get _status => order['status'] as String? ?? 'placed';

  List<Widget> _actions() {
    switch (_status) {
      case 'payment_confirmed':
        return [_actionBtn('Start preparing', () => onAction(OrderStatus.preparing))];
      case 'preparing':
        return [_actionBtn('Mark dispatched', () => onAction(OrderStatus.dispatched))];
      case 'dispatched':
        return [
          _actionBtn('Out for delivery', () => onAction(OrderStatus.outForDelivery)),
        ];
      case 'out_for_delivery':
        return [
          _actionBtn('Show delivery QR', onDeliveryQr, primary: false),
          _actionBtn('Mark delivered', () => onAction(OrderStatus.delivered)),
        ];
      default:
        return const [];
    }
  }

  Widget _actionBtn(String label, VoidCallback onTap, {bool primary = true}) {
    return ElevatedButton(onPressed: onTap, child: Text(label));
  }

  @override
  Widget build(BuildContext context) {
    final name = order['customerName'] as String? ?? '—';
    final phone = order['customerPhone'] as String? ?? '—';
    final addr = order['deliveryAddress'] as String? ?? '—';
    final tracker = order['trackerCode'] as String? ?? '';
    final distance = order['distanceKm'];
    final total = order['total'];
    final fee = order['dispatchFee'];
    final items = (order['items'] as List? ?? const [])
        .cast<Map<String, dynamic>>();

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
                    tracker,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, letterSpacing: 1),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(_status, style: Theme.of(context).textTheme.labelSmall),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _kv('Customer', '$name • $phone'),
            _kv('Deliver to', addr),
            _kv('Distance', distance == null ? '—' : '$distance km'),
            _kv('Delivery fee', fee == null ? '—' : '₦$fee'),
            _kv('Order total', total == null ? '—' : '₦$total'),
            const SizedBox(height: 6),
            Text(
              items.map((e) => '${e['quantity']} × ${e['name']}').join(', '),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              OutlinedButton.icon(
                onPressed: onTrack,
                icon: const Icon(Icons.track_changes, size: 18),
                label: const Text('Track'),
              ),
              ..._actions(),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _kv(String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
              width: 90,
              child: Text(k, style: const TextStyle(color: Colors.grey))),
          Expanded(child: Text(v)),
        ],
      ),
    );
  }
}

class _DeliveryQrDialog extends StatelessWidget {
  const _DeliveryQrDialog({required this.orderId, required this.token});
  final String orderId;
  final String token;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Delivery QR'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Customer scans this to mark the order delivered. The QR is single-use and expires in 5 minutes.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(8),
            color: Colors.white,
            child: QrImageView(data: token, size: 220),
          ),
          const SizedBox(height: 8),
          SelectableText(token,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 11)),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Done')),
      ],
    );
  }
}