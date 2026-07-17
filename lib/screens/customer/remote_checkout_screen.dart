import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/people.dart';
import '../../providers/cart_provider.dart';
import '../../providers/dispatcher_provider.dart';
import '../../repositories/http_remote_order_repository.dart';
import '../../widgets/primary_button.dart';
import 'order_confirmation_screen.dart';

/// Delivery checkout (locked-in spec — remote flow). Customer picks a
/// dispatcher from those currently available, enters the delivery address
/// and an estimated distance, then places the order. The server recalculates
/// the dispatch fee from the dispatcher's rate card and rejects the order if
/// stock or the dispatcher's availability has changed since selection.
class RemoteCheckoutScreen extends StatefulWidget {
  const RemoteCheckoutScreen({super.key});
  @override
  State<RemoteCheckoutScreen> createState() => _RemoteCheckoutScreenState();
}

class _RemoteCheckoutScreenState extends State<RemoteCheckoutScreen> {
  final _addressCtrl = TextEditingController();
  final _distanceCtrl = TextEditingController(text: '3');
  final _notesCtrl = TextEditingController();
  DispatcherInfo? _selected;
  bool _placing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<DispatcherProvider>().loadAvailable();
    });
  }

  @override
  void dispose() {
    _addressCtrl.dispose();
    _distanceCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  double get _distanceKm {
    final v = double.tryParse(_distanceCtrl.text.trim());
    return v == null || v < 0 ? 0 : v;
  }

  double? get _dispatchFee => _selected?.estimateCost(distanceKm: _distanceKm);

  double get _subtotal => context.read<CartProvider>().subtotal;
  double get _total => _subtotal + (_dispatchFee ?? 0);

  Future<void> _placeOrder() async {
    final address = _addressCtrl.text.trim();
    if (address.length < 5) {
      setState(() => _error = 'Enter a delivery address.');
      return;
    }
    if (_selected == null) {
      setState(() => _error = 'Pick a dispatcher.');
      return;
    }
    setState(() {
      _placing = true;
      _error = null;
    });
    final cart = context.read<CartProvider>();
    try {
      final order = await context.read<HttpRemoteOrderRepository>().placeRemote(
            PlaceRemoteInput(
              dispatcherId: _selected!.id,
              deliveryAddress: address,
              distanceKm: _distanceKm,
              notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
              items: cart.items.entries
                  .map((e) => (menuItemId: e.key.id, quantity: e.value))
                  .toList(),
            ),
          );
      cart.clear();
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => OrderConfirmationScreen(order: order),
      ));
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _placing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final dispatchers = context.watch<DispatcherProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Delivery checkout')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (cart.items.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: Text('Your cart is empty.')),
            ),
          if (cart.items.isNotEmpty) ...[
            const Text('Order summary',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            for (final e in cart.items.entries)
              ListTile(
                dense: true,
                title: Text(e.key.name),
                subtitle: Text('x${e.value}'),
                trailing: Text('₦${(e.key.price * e.value).toStringAsFixed(2)}'),
              ),
            const Divider(),
          ],
          const SizedBox(height: 8),
          const Text('Delivery address',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          TextField(
            controller: _addressCtrl,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              hintText: 'Street, building, landmark…',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.place),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _distanceCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Estimated distance (km)',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.route),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _notesCtrl,
            minLines: 1,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Order notes (optional)',
              hintText: 'Gate code, "call on arrival", no onions…',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.note_alt_outlined),
            ),
          ),
          const SizedBox(height: 16),
          const Text('Pick a dispatcher',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          if (dispatchers.isLoading)
            const Center(child: CircularProgressIndicator()),
          if (dispatchers.error != null)
            Text(dispatchers.error!,
                style: const TextStyle(color: Colors.red)),
          if (!dispatchers.isLoading && dispatchers.available.isEmpty)
            const Text(
                'No dispatchers are available right now. Please try again later.'),
          for (final d in dispatchers.available)
            _DispatcherTile(
              d: d,
              selected: _selected?.id == d.id,
              distance: _distanceKm,
              onTap: () => setState(() => _selected = d),
            ),
          const SizedBox(height: 16),
          Card(
            color: Theme.of(context).colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  _kv('Subtotal', '₦${_subtotal.toStringAsFixed(2)}'),
                  if (_dispatchFee != null)
                    _kv('Delivery',
                        '₦${_dispatchFee!.toStringAsFixed(2)}  (~$_distanceKm km)'),
                  const Divider(),
                  _kv('Total', '₦${_total.toStringAsFixed(2)}', bold: true),
                ],
              ),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(_error!,
                  style: const TextStyle(color: Colors.red)),
            ),
          const SizedBox(height: 16),
          PrimaryButton(
            text: _placing ? 'Placing…' : 'Place delivery order',
            onPressed: _placing ||
                    cart.items.isEmpty ||
                    _selected == null ||
                    dispatchers.available.isEmpty
                ? null
                : _placeOrder,
          ),
        ],
      ),
    );
  }

  Widget _kv(String k, String v, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(k,
              style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
          Text(v,
              style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
        ],
      ),
    );
  }
}

class _DispatcherTile extends StatelessWidget {
  const _DispatcherTile({
    required this.d,
    required this.selected,
    required this.distance,
    required this.onTap,
  });

  final DispatcherInfo d;
  final bool selected;
  final double distance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fee = d.estimateCost(distanceKm: distance);
    return Card(
      color: selected ? Theme.of(context).colorScheme.primaryContainer : null,
      child: ListTile(
        onTap: onTap,
        leading: const Icon(Icons.delivery_dining),
        title: Text(d.fullName,
            style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(
          '${d.vehicleType?.name ?? '—'} • ⭐ ${d.rating.toStringAsFixed(1)} (${d.totalDeliveries})\n'
          '~${d.avgDeliveryMinutes} min • ${d.availability.name}',
        ),
        isThreeLine: true,
        trailing: Text('₦${fee.toStringAsFixed(2)}',
            style: const TextStyle(fontWeight: FontWeight.bold)),
      ),
    );
  }
}