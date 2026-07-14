import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/menu_provider.dart';
import '../../providers/waiter_provider.dart';
import '../../widgets/brand_logo.dart';
import '../orders/order_history_screen.dart';
import 'menu_management_screen.dart';
import 'staff_management_screen.dart';
import 'tables_management_screen.dart';

/// Admin home. Lists the four entry points: menu management, tables (with
/// QR), staff (dispatchers + waiters), and order queue. Each entry point is
/// built out in its own screen so this file stays small.
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  @override
  void initState() {
    super.initState();
    // Kick off initial loads so the entry-point screens render fast.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<MenuProvider>().loadAllForAdmin();
      context.read<WaiterProvider>().loadFree();
    });
  }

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
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Hi ${user?.fullName ?? 'admin'}',
              style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text('Signed in as ${user?.email ?? ''}'),
          const SizedBox(height: 24),
          _AdminTile(
            icon: Icons.restaurant_menu,
            title: 'Menu',
            subtitle: 'Add, edit, toggle availability, manage stock.',
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const MenuManagementScreen(),
            )),
          ),
          _AdminTile(
            icon: Icons.table_restaurant,
            title: 'Tables & QR codes',
            subtitle: 'Create the in-restaurant table QR codes customers scan.',
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const TablesManagementScreen(),
            )),
          ),
          _AdminTile(
            icon: Icons.badge,
            title: 'Staff',
            subtitle: 'Create and manage dispatcher + waiter accounts.',
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const StaffManagementScreen(),
            )),
          ),
          _AdminTile(
            icon: Icons.receipt_long,
            title: 'Orders',
            subtitle: 'Live order queue (realtime lands in Step 8).',
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const OrderHistoryScreen(),
            )),
          ),
        ],
      ),
    );
  }
}

class _AdminTile extends StatelessWidget {
  const _AdminTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: Icon(icon, size: 32),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}