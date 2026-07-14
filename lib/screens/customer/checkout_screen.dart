import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/people.dart';
import '../../providers/cart_provider.dart';
import '../../providers/restaurant_provider.dart';
import '../../providers/waiter_provider.dart';
import '../../widgets/primary_button.dart';
import 'order_confirmation_screen.dart';

/// In-restaurant checkout (locked-in spec).
/// Step 1: customer picks a waiter from the list of `free` waiters.
/// Step 2: customer reviews the cart + table.
/// Step 3: tap Place order → calls `placeInRestaurant`, which atomically
///         decrements stock + creates the order + flips the waiter to
///         'occupied' (server-side, in a transaction).
class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});
  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  WaiterInfo? _selected;
  bool _isPlacing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<WaiterProvider>().loadFree();
    });
  }

  Future<void> _placeOrder() async {
    if (_selected == null) {
      setState(() => _error = 'Pick a waiter to take your order.');
      return;
    }
    setState(() {
      _isPlacing = true;
      _error = null;
    });
    final cart = context.read<CartProvider>();
    final order = await cart.placeInRestaurant(waiterId: _selected!.id);
    if (!mounted) return;
    if (order != null) {
      Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => OrderConfirmationScreen(order: order),
      ));
    } else {
      setState(() {
        _isPlacing = false;
        _error = cart.checkoutError ?? 'Could not place the order.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final waiters = context.watch<WaiterProvider>();
    final table = context.watch<RestaurantProvider>().scannedTable;

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (table != null)
            ListTile(
              leading: const Icon(Icons.table_restaurant),
              title: Text('Table: ${table.label}'),
            ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('Pick your waiter', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ),
          if (waiters.isLoading) const Center(child: CircularProgressIndicator()),
          if (waiters.error != null) Text(waiters.error!, style: const TextStyle(color: Colors.red)),
          if (!waiters.isLoading && waiters.free.isEmpty)
            const Text('No waiters are free right now. Please wave down a staff member.'),
          RadioGroup<String>(
            groupValue: _selected?.id,
            onChanged: (v) {
              if (v == null) return;
              setState(() => _selected = waiters.free.firstWhere((w) => w.id == v));
            },
            child: Column(
              children: [
                for (final w in waiters.free)
                  Card(
                    child: RadioListTile<String>(
                      value: w.id,
                      title: Text(w.fullName),
                      subtitle: const Text('Free'),
                    ),
                  ),
              ],
            ),
          ),
          const Divider(),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('Order summary', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ),
          for (final e in cart.items.entries)
            ListTile(
              dense: true,
              title: Text(e.key.name),
              subtitle: Text('x${e.value}'),
              trailing: Text('₦${(e.key.price * e.value).toStringAsFixed(2)}'),
            ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Total', style: TextStyle(fontWeight: FontWeight.bold)),
              Text('₦${cart.total.toStringAsFixed(2)}',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 12),
          if (_error != null) Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(_error!, style: const TextStyle(color: Colors.red)),
          ),
          const SizedBox(height: 12),
          PrimaryButton(
            text: _isPlacing ? 'Placing…' : 'Place order',
            onPressed: _isPlacing ? null : _placeOrder,
          ),
        ],
      ),
    );
  }
}