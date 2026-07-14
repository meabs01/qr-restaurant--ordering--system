import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../widgets/brand_logo.dart';

/// Placeholder dispatch-agent home. Phase 5 will fill this with the live
/// order queue, accept/out_for_delivery transitions, and the delivery-QR
/// generator.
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
              'Hi ${user?.fullName ?? 'agent'}',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text('Signed in as ${user?.email ?? ''}'),
            const SizedBox(height: 32),
            const Text('Assigned orders and delivery QR generation land here in Phase 5.'),
          ],
        ),
      ),
    );
  }
}