import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/constants/app_colors.dart';
import '../../models/order.dart';
import '../../providers/order_provider.dart';
import '../../widgets/brand_logo.dart';

/// Payment-confirmation QR shown to the customer after server verification.
/// This is the QR the waiter must scan; it is different from the tracker code.
class PaymentQrScreen extends StatefulWidget {
  const PaymentQrScreen({super.key, required this.orderId});
  final String orderId;

  @override
  State<PaymentQrScreen> createState() => _PaymentQrScreenState();
}

class _PaymentQrScreenState extends State<PaymentQrScreen> {
  @override
  void initState() {
    super.initState();
    final p = context.read<OrderProvider>();
    if (p.paymentQrToken == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        p.verifyPayment(orderId: widget.orderId);
      });
    }
  }

  Future<void> _copy(String label, String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$label copied')),
      );
    }
  }

  void _goHome() {
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OrderProvider>();
    final order = provider.lastOrder;
    final token = provider.paymentQrToken;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goHome();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Back to home',
            icon: const Icon(Icons.arrow_back),
            onPressed: _goHome,
          ),
          title: const BrandLogo(),
          centerTitle: true,
        ),
        body: SafeArea(
          child: provider.isVerifying && order == null
              ? const Center(child: CircularProgressIndicator())
              : SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(Icons.verified, size: 42, color: Colors.green),
                      const SizedBox(height: 8),
                      const Text(
                        'Payment confirmed',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        order == null ? 'Order ${widget.orderId}' : 'Order ${order.trackerCode}',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      if (order != null) ...[
                        _ReferenceCard(order: order, onCopy: _copy),
                        const SizedBox(height: 14),
                        _ItemsCard(order: order),
                        const SizedBox(height: 14),
                      ],
                      Card(
                        color: const Color(0xFFFFF1E8),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 16, 14, 18),
                          child: Column(
                            children: [
                              const Text(
                                'SHOW THIS PAYMENT QR TO YOUR WAITER',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: .5,
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'This is not the tracker QR. The waiter scans this one to confirm payment.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: AppColors.textLight),
                              ),
                              const SizedBox(height: 14),
                              if (provider.isVerifying)
                                const CircularProgressIndicator()
                              else if (token == null)
                                const Text('Payment QR not available yet.')
                              else
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  color: Colors.white,
                                  child: QrImageView(data: token, size: 270),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'The payment QR is single-use. Keep this screen open until your waiter confirms the order.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textLight, fontSize: 12),
                      ),
                      if (order != null) ...[
                        const SizedBox(height: 16),
                        Text(
                          'Total: ₦${order.total.toStringAsFixed(2)}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

class _ReferenceCard extends StatelessWidget {
  const _ReferenceCard({required this.order, required this.onCopy});
  final Order order;
  final Future<void> Function(String label, String value) onCopy;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              _CopyRow(
                label: 'Tracker',
                value: order.trackerCode,
                onCopy: () => onCopy('Tracker', order.trackerCode),
              ),
              _CopyRow(
                label: 'Order ID',
                value: order.id,
                onCopy: () => onCopy('Order ID', order.id),
              ),
            ],
          ),
        ),
      );
}

class _ItemsCard extends StatelessWidget {
  const _ItemsCard({required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('What you ordered', style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              for (final item in order.items)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(child: Text('${item.quantity} × ${item.name}')),
                      Text('₦${item.lineTotal.toStringAsFixed(2)}'),
                    ],
                  ),
                ),
              const Divider(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Total', style: TextStyle(fontWeight: FontWeight.bold)),
                  Text('₦${order.total.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                ],
              ),
            ],
          ),
        ),
      );
}

class _CopyRow extends StatelessWidget {
  const _CopyRow({required this.label, required this.value, required this.onCopy});
  final String label;
  final String value;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          SizedBox(width: 70, child: Text(label, style: const TextStyle(color: AppColors.textLight))),
          Expanded(child: SelectableText(value, maxLines: 1)),
          IconButton(
            tooltip: 'Copy $label',
            icon: const Icon(Icons.copy_outlined, size: 18),
            onPressed: onCopy,
          ),
        ],
      );
}
