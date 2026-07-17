import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/constants/app_colors.dart';
import '../../models/order.dart';
import '../../widgets/brand_logo.dart';
import 'payment_screen.dart';

/// Post-order confirmation. The content scrolls while the payment action stays
/// pinned above the safe area, so it cannot disappear behind the navigation bar.
class OrderConfirmationScreen extends StatelessWidget {
  const OrderConfirmationScreen({super.key, required this.order});
  final Order order;

  Future<void> _copy(BuildContext context, String label, String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$label copied')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const BrandLogo(),
        automaticallyImplyLeading: false,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
        children: [
          const Icon(Icons.check_circle, color: Colors.green, size: 72),
          const SizedBox(height: 10),
          const Text(
            'Order placed!',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          _Card(
            title: 'Order reference',
            child: Column(
              children: [
                QrImageView(data: order.trackerCode, size: 150),
                const SizedBox(height: 6),
                Text(
                  order.trackerCode,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 2,
                  ),
                ),
                const SizedBox(height: 8),
                _CopyRow(
                  label: 'Tracker',
                  value: order.trackerCode,
                  onCopy: () => _copy(context, 'Tracker', order.trackerCode),
                ),
                _CopyRow(
                  label: 'Order ID',
                  value: order.id,
                  onCopy: () => _copy(context, 'Order ID', order.id),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _Card(
            title: 'What you ordered',
            child: Column(
              children: [
                for (final item in order.items)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        Expanded(child: Text('${item.quantity} × ${item.name}')),
                        Text(
                          '₦${item.lineTotal.toStringAsFixed(2)}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                const Divider(height: 20),
                _TotalRow(label: 'Subtotal', value: '₦${order.subtotal.toStringAsFixed(2)}'),
                if (order.dispatchFee != null)
                  _TotalRow(label: 'Delivery', value: '₦${order.dispatchFee!.toStringAsFixed(2)}'),
                const SizedBox(height: 4),
                _TotalRow(
                  label: 'Total',
                  value: '₦${order.total.toStringAsFixed(2)}',
                  bold: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const Card(
            color: Color(0xFFFFF1E8),
            child: Padding(
              padding: EdgeInsets.all(14),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: AppColors.primary),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Pay securely in the app. After verification, you will receive a payment QR for your waiter.',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            padding: const EdgeInsets.symmetric(vertical: 15),
          ),
          icon: const Icon(Icons.lock_outline),
          label: Text('Pay ₦${order.total.toStringAsFixed(2)} now'),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => PaymentScreen(order: order)),
          ),
        ),
      ),
    );
  }
}

class _CopyRow extends StatelessWidget {
  const _CopyRow({required this.label, required this.value, required this.onCopy});
  final String label;
  final String value;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(width: 72, child: Text(label, style: const TextStyle(color: AppColors.textLight))),
        Expanded(child: SelectableText(value, maxLines: 1)),
        IconButton(
          tooltip: 'Copy $label',
          icon: const Icon(Icons.copy_outlined, size: 18),
          onPressed: onCopy,
        ),
      ],
    );
  }
}

class _TotalRow extends StatelessWidget {
  const _TotalRow({required this.label, required this.value, this.bold = false});
  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: TextStyle(fontWeight: bold ? FontWeight.bold : null)),
            Text(value, style: TextStyle(fontWeight: bold ? FontWeight.bold : null)),
          ],
        ),
      );
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              child,
            ],
          ),
        ),
      );
}
