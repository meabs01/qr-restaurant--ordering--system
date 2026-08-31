import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/constants/app_colors.dart';
import '../../models/order.dart';
import '../../providers/restaurant_provider.dart';
import '../../repositories/http_order_lookup_repository.dart';
import '../../services/receipt_pdf.dart';
import '../../widgets/brand_logo.dart';

/// Branded receipt for a paid order. Download/share or print the PDF, and copy
/// the order references. The QR encodes the HMAC-signed receipt token.
class ReceiptScreen extends StatefulWidget {
  const ReceiptScreen({super.key, required this.order});
  final Order order;

  @override
  State<ReceiptScreen> createState() => _ReceiptScreenState();
}

class _ReceiptScreenState extends State<ReceiptScreen> {
  bool _building = false;
  bool _emailing = false;
  String? _error;

  String get _restaurantName =>
      context.read<RestaurantProvider>().restaurant?.name ?? 'Melodian';

  Future<File> _buildPdf(String token) => ReceiptPdfBuilder.build(
        order: widget.order,
        receiptToken: token,
        restaurantName: _restaurantName,
      );

  Future<void> _run(Future<void> Function(String token) action) async {
    setState(() {
      _building = true;
      _error = null;
    });
    try {
      final token = widget.order.receiptToken;
      if (token == null) {
        throw StateError('This order has no receipt yet (payment not confirmed).');
      }
      await action(token);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _building = false);
    }
  }

  Future<void> _download() => _run((token) async {
        final file = await _buildPdf(token);
        await Share.shareXFiles([XFile(file.path)], text: 'Receipt ${widget.order.trackerCode}');
      });

  Future<void> _print() => _run((token) async {
        final file = await _buildPdf(token);
        final bytes = await file.readAsBytes();
        await Printing.layoutPdf(onLayout: (_) async => bytes);
      });

  Future<void> _emailReceipt() async {
    setState(() {
      _emailing = true;
      _error = null;
    });
    try {
      final repo = context.read<HttpOrderLookupRepository>();
      final ok = await repo.emailReceipt(widget.order.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ok ? 'Receipt with QR code emailed successfully!' : 'Receipt email queued.'),
            backgroundColor: AppColors.primary,
          ),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'Failed to email receipt: $e');
    } finally {
      if (mounted) setState(() => _emailing = false);
    }
  }

  Future<void> _copy(String label, String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$label copied')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final token = order.receiptToken;

    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F9),
      appBar: AppBar(title: const BrandLogo()),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.primary, Color(0xFFE54E00)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('OFFICIAL RECEIPT',
                    style: TextStyle(color: Colors.white70, fontSize: 11, letterSpacing: 2)),
                const SizedBox(height: 4),
                Text(order.trackerCode,
                    style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold, letterSpacing: 1)),
                const SizedBox(height: 4),
                Text('Total ₦${order.total.toStringAsFixed(2)}',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  _CopyRow(label: 'Tracker', value: order.trackerCode, onCopy: () => _copy('Tracker', order.trackerCode)),
                  _CopyRow(label: 'Order ID', value: order.id, onCopy: () => _copy('Order ID', order.id)),
                  _InfoRow(label: 'Type', value: order.orderType.label),
                  if (order.tableLabel != null) _InfoRow(label: 'Table', value: order.tableLabel!),
                  if (order.deliveryAddress != null) _InfoRow(label: 'Deliver to', value: order.deliveryAddress!),
                  _InfoRow(label: 'Placed', value: _formatDate(order.placedAt)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Items', style: TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  for (final i in order.items)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(child: Text('${i.quantity} × ${i.name}')),
                          Text('₦${i.lineTotal.toStringAsFixed(2)}'),
                        ],
                      ),
                    ),
                  const Divider(height: 20),
                  _InfoRow(label: 'Subtotal', value: '₦${order.subtotal.toStringAsFixed(2)}'),
                  if (order.dispatchFee != null)
                    _InfoRow(label: 'Delivery', value: '₦${order.dispatchFee!.toStringAsFixed(2)}'),
                  _InfoRow(label: 'Total', value: '₦${order.total.toStringAsFixed(2)}', bold: true),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (token != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    const Text('Scan to verify', style: TextStyle(color: AppColors.textLight)),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      color: Colors.white,
                      child: QrImageView(data: token, size: 180),
                    ),
                  ],
                ),
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'Payment has not been confirmed yet — the receipt QR appears once the order is paid.',
                textAlign: TextAlign.center,
              ),
            ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: token == null || _building ? null : _download,
                  icon: _building
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.download),
                  label: Text(_building ? 'Working…' : 'Download'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: token == null || _emailing ? null : _emailReceipt,
                  icon: _emailing
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.email_outlined),
                  label: Text(_emailing ? 'Sending…' : 'Email QR'),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.outlined(
                tooltip: 'Print',
                padding: const EdgeInsets.all(12),
                onPressed: token == null || _building ? null : _print,
                icon: const Icon(Icons.print_outlined),
              ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
        ],
      ),
    );
  }

  String _formatDate(DateTime d) =>
      '${d.day}/${d.month}/${d.year} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

class _CopyRow extends StatelessWidget {
  const _CopyRow({required this.label, required this.value, required this.onCopy});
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

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value, this.bold = false});
  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: TextStyle(fontWeight: bold ? FontWeight.bold : null, color: bold ? null : AppColors.textLight)),
            Text(value, style: TextStyle(fontWeight: bold ? FontWeight.bold : null)),
          ],
        ),
      );
}
