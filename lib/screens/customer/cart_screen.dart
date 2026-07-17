import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/menu_item.dart';
import '../../providers/cart_provider.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/primary_button.dart';
import 'checkout_screen.dart';
import 'remote_checkout_screen.dart';

class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final entries = cart.items.entries.toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Your cart')),
      body: Column(
        children: [
          Expanded(
            child: entries.isEmpty
                ? const EmptyState(
                    icon: Icons.shopping_bag_outlined,
                    title: 'Your cart is empty',
                    subtitle: 'Browse the menu and add something delicious.',
                  )
                : ListView.separated(
                    itemCount: entries.length,
                    separatorBuilder: (_, __) => const Divider(height: 0),
                    itemBuilder: (_, i) {
                      final e = entries[i];
                      return _CartRow(item: e.key, quantity: e.value);
                    },
                  ),
          ),
          if (entries.isNotEmpty) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _TotalRow(label: 'Subtotal', value: '₦${cart.subtotal.toStringAsFixed(2)}'),
                  const SizedBox(height: 6),
                  _TotalRow(
                    label: 'Total',
                    value: '₦${cart.total.toStringAsFixed(2)}',
                    bold: true,
                  ),
                  const SizedBox(height: 12),
                  PrimaryButton(
                    text: cart.isDelivery ? 'Delivery checkout' : 'Checkout',
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => cart.isDelivery
                          ? const RemoteCheckoutScreen()
                          : const CheckoutScreen(),
                    )),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CartRow extends StatelessWidget {
  const _CartRow({required this.item, required this.quantity});
  final MenuItem item;
  final int quantity;

  @override
  Widget build(BuildContext context) {
    final cart = context.read<CartProvider>();
    return ListTile(
      leading: const CircleAvatar(child: Icon(Icons.fastfood)),
      title: Text(item.name),
      subtitle: Text('₦${item.price.toStringAsFixed(2)}  •  Line: ₦${(item.price * quantity).toStringAsFixed(2)}'),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.remove_circle_outline),
            onPressed: () => cart.setQuantity(item, quantity - 1),
          ),
          Text('$quantity'),
          IconButton(
            icon: const Icon(Icons.add_circle_outline),
            onPressed: () => cart.setQuantity(item, quantity + 1),
          ),
        ],
      ),
    );
  }
}

class _TotalRow extends StatelessWidget {
  const _TotalRow({required this.label, required this.value, this.bold = false});
  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
        Text(value, style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
      ],
    );
  }
}