import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/user_role.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/brand_logo.dart';

/// Placeholder waiter home. Phase 3/4 will fill this with:
/// - the waiter's assigned in-restaurant orders,
/// - a status toggle (free / occupied / offline),
/// - a QR scanner button for confirming the customer's payment QR.
class WaiterHomeScreen extends StatelessWidget {
  const WaiterHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    return Scaffold(
      appBar: AppBar(
        title: const BrandLogo(),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Logout',
            icon: const Icon(Icons.logout),
            onPressed: context.read<AuthProvider>().logout,
          ),
        ],
      ),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Hi ${user?.fullName ?? 'waiter'}',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text('Signed in as ${user?.email ?? ''}'),
            const SizedBox(height: 8),
            Text('Status: ${user?.waiterStatus?.name ?? WaiterStatus.offline.name}'),
            const SizedBox(height: 32),
            const Text('Assigned orders + payment-QR scanner land here in Phase 3/4.'),
          ],
        ),
      ),
    );
  }
}