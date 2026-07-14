import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';

/// Live order queue (admin). Step 8 will replace the manual refresh with
/// a WebSocket subscription; for now this polls via RefreshIndicator.
class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({super.key});
  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // We touch AuthProvider here so a logged-out admin never hits the
    // placeholder error below — but the body just acknowledges that the
    // admin orders list lands in Step 4/5.
    context.read<AuthProvider>();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      // No `/api/admin/orders` endpoint yet — added in Step 4/5 (in-restaurant
      // and remote status transitions). The screen surfaces that gap honestly.
      _error = 'Admin order list lands in Step 4/5 (in-restaurant + remote transitions).';
    } catch (e) {
      _error = e.toString();
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Orders')),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_isLoading) const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator()),
            ),
            if (_error != null) Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(child: Text(_error!)),
            ),
          ],
        ),
      ),
    );
  }
}