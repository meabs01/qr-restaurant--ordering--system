import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../../models/qr_token.dart';
import '../../providers/order_provider.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/qr_scan_overlay.dart';

/// Waiter-side QR scanner. Two scan modes:
///  - `payment`: scans the customer's payment QR. Backend atomic-consumes it
///    (locked-in spec §2 item 2) and transitions placed → payment_confirmed.
///  - `dispatch` / `delivery`: other QR purposes land in Step 7.
class WaiterScannerScreen extends StatefulWidget {
  const WaiterScannerScreen({super.key, this.purpose = QrTokenPurpose.payment});

  final QrTokenPurpose purpose;

  @override
  State<WaiterScannerScreen> createState() => _WaiterScannerScreenState();
}

class _WaiterScannerScreenState extends State<WaiterScannerScreen> {
  final MobileScannerController _controller = MobileScannerController();
  bool _handled = false;
  String? _result;
  bool _isOk = false;
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _messageFor(String? error, int? status) {
    switch (error) {
      case 'token_not_found':
        return 'That is not a payment QR. Ask the customer to show the large QR on their Payment confirmed screen, not the tracker QR.';
      case 'token_already_used':
        return 'This payment QR was already used.';
      case 'token_expired':
        return 'This payment QR has expired. Ask the customer to reopen payment confirmation.';
      case 'token_invalid':
        return 'This QR is invalid. Scan the customer payment QR again.';
      default:
        if (status == 401) return 'Your session has expired. Please log in again.';
        return 'Could not confirm payment. Check the connection and scan again.';
    }
  }

  Future<void> _onCode(String code) async {
    if (_handled || _busy) return;
    _handled = true;
    _busy = true;
    final result = await context.read<OrderProvider>().consumeQr(code);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _result = result.ok ? 'ok' : _messageFor(result.error, result.status);
      _isOk = result.ok;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const BrandMark(size: 32),
        actions: [
          IconButton(
            tooltip: 'Toggle torch',
            icon: const Icon(Icons.flash_on),
            onPressed: () => _controller.toggleTorch(),
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: (capture) {
              if (capture.barcodes.isEmpty) return;
              final code = capture.barcodes.first.rawValue;
              if (code != null) _onCode(code);
            },
          ),
          const QrScanOverlay(),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              color: Colors.black.withValues(alpha: 0.7),
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_result == null)
                    const Text(
                      'Point the camera at the customer\'s payment QR.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white),
                    )
                  else if (_isOk)
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check_circle, color: Colors.greenAccent),
                        SizedBox(width: 8),
                        Text('Payment confirmed!',
                            style: TextStyle(color: Colors.greenAccent)),
                      ],
                    )
                  else
                    Text(
                      'Could not confirm: ${_result!}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.redAccent),
                    ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _handled = false;
                        _result = null;
                      });
                    },
                    child: Text(_result == null ? 'Cancel' : 'Scan another'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}