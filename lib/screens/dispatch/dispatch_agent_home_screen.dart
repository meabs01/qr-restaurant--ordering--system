import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../widgets/brand_logo.dart';

/// Placeholder dispatcher home. Phase 7 will fill this with the assigned
/// orders queue, accept/out_for_delivery transitions, and the delivery-QR
/// generator for handoff to the customer.
class DispatchAgentHomeScreen extends StatelessWidget {
  const DispatchAgentHomeScreen({super.key});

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
              'Hi ${user?.fullName ?? 'dispatcher'}',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text('Signed in as ${user?.email ?? ''}'),
            const SizedBox(height: 32),
            const Text('Assigned orders land here in Phase 7.'),
          ],
        ),
      ),
    );
  }
}