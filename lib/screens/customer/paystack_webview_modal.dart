import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/constants/app_colors.dart';
import '../../widgets/brand_logo.dart';

/// In-app Paystack Checkout. The WebView only reports a callback reference;
/// the caller must still verify it with the backend before showing success.
class PaystackWebviewModal extends StatefulWidget {
  const PaystackWebviewModal({
    super.key,
    required this.authorizationUrl,
    required this.reference,
    required this.callbackUrl,
  });

  final String authorizationUrl;
  final String reference;
  final String callbackUrl;

  @override
  State<PaystackWebviewModal> createState() => _PaystackWebviewModalState();
}

class _PaystackWebviewModalState extends State<PaystackWebviewModal> {
  late final WebViewController _controller;
  bool _loading = true;
  bool _finished = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (url) {
            if (mounted) setState(() => _loading = true);
          },
          onPageFinished: (url) {
            if (mounted) setState(() => _loading = false);
          },
          onNavigationRequest: (request) {
            final uri = Uri.tryParse(request.url);
            if (uri != null && _isCallback(uri)) {
              _complete(uri.queryParameters['reference'] ?? widget.reference);
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
          onWebResourceError: (error) {
            if (!mounted || error.isForMainFrame != true) return;
            setState(() {
              _loading = false;
              _error = 'Unable to load Paystack checkout. Check your connection.';
            });
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.authorizationUrl));
  }

  bool _isCallback(Uri uri) {
    final callback = Uri.tryParse(widget.callbackUrl);
    if (callback == null) return false;
    return uri.host == callback.host &&
        uri.path == callback.path &&
        uri.queryParameters.containsKey('reference');
  }

  void _complete(String reference) {
    if (_finished) return;
    _finished = true;
    Navigator.of(context).pop(reference);
  }

  Future<void> _cancel() async {
    if (_finished) return;
    _finished = true;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _cancel();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Cancel payment',
            icon: const Icon(Icons.close),
            onPressed: _cancel,
          ),
          title: const BrandLogo(fontSize: 20),
          actions: [
            IconButton(
              tooltip: 'Reload checkout',
              icon: const Icon(Icons.refresh),
              onPressed: () => _controller.reload(),
            ),
          ],
        ),
        body: Stack(
          children: [
            if (_error == null)
              WebViewWidget(controller: _controller)
            else
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.wifi_off, size: 48, color: AppColors.primary),
                      const SizedBox(height: 12),
                      Text(_error!, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: () {
                          setState(() => _error = null);
                          _controller.reload();
                        },
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
            if (_loading)
              const LinearProgressIndicator(
                minHeight: 3,
                color: AppColors.primary,
              ),
          ],
        ),
      ),
    );
  }
}
