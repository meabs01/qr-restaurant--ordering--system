import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../models/order.dart';
import '../../providers/order_provider.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/primary_button.dart';
import 'paystack_webview_modal.dart';
import 'payment_qr_screen.dart';

/// Server-initialized, in-app Paystack checkout. The WebView callback only
/// supplies a reference; the backend remains the source of truth for payment.
class PaymentScreen extends StatefulWidget {
  const PaymentScreen({super.key, required this.order});
  final Order order;

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  static const _callbackUrl = 'https://example.com/melodian-paystack-return';
  bool _starting = false;

  Future<void> _startPayment() async {
    setState(() => _starting = true);
    final provider = context.read<OrderProvider>();
    final initialized = await provider.initializePayment(
      orderId: widget.order.id,
      callbackUrl: _callbackUrl,
    );
    if (!mounted) return;
    setState(() => _starting = false);
    if (initialized == null) return;

    final reference = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => PaystackWebviewModal(
          authorizationUrl: initialized.authorizationUrl,
          reference: initialized.reference,
          callbackUrl: _callbackUrl,
        ),
      ),
    );
    if (!mounted || reference == null) return;

    final ok = await provider.verifyPayment(
      orderId: widget.order.id,
      reference: reference,
    );
    if (!mounted || !ok) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => PaymentQrScreen(orderId: widget.order.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final provider = context.watch<OrderProvider>();

    return Scaffold(
      appBar: AppBar(title: const BrandLogo(), centerTitle: true),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const SizedBox(height: 12),
          const Icon(Icons.lock_outline, size: 44, color: AppColors.primary),
          const SizedBox(height: 12),
          const Text(
            'Secure payment',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            'Pay ₦${order.total.toStringAsFixed(2)} for order ${order.trackerCode}',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          Card(
            color: AppColors.primary.withValues(alpha: 0.08),
            child: const Padding(
              padding: EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(Icons.verified_user_outlined, color: AppColors.primary),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Paystack checkout opens securely inside the app. Your payment is confirmed by the restaurant server.',
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          PrimaryButton(
            text: _starting || provider.isInitializing
                ? 'Starting secure checkout…'
                : 'Pay ₦${order.total.toStringAsFixed(2)} now',
            onPressed: _starting || provider.isInitializing ? null : _startPayment,
          ),
          if (provider.error != null) ...[
            const SizedBox(height: 16),
            Text(
              provider.error!,
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 24),
          const Text(
            'Use a Paystack sandbox test card when testing payments. Close the checkout to cancel and try again.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textLight),
          ),
        ],
      ),
    );
  }
}
