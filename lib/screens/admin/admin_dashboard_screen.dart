import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../providers/auth_provider.dart';
import '../../providers/menu_provider.dart';
import '../../widgets/app_shell.dart';
import 'admin_analytics_screen.dart';
import 'admin_orders_screen.dart';
import 'menu_management_screen.dart';
import 'staff_management_screen.dart';
import 'tables_management_screen.dart';

/// Admin home — the shared branded shell with five tabs (Dashboard, Menu,
/// Tables, Staff, Orders). Tabs are kept mounted in an IndexedStack so each
/// preserves its scroll/state.
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  int _index = 0;

  static const _labels = ['Home', 'Menu', 'Tables', 'Staff', 'Orders'];
  static const _icons = [
    Icons.bar_chart_rounded,
    Icons.restaurant_menu_rounded,
    Icons.table_restaurant_rounded,
    Icons.badge_rounded,
    Icons.receipt_long_rounded,
  ];

  late final List<Widget> _tabs = const [
    AdminAnalyticsScreen(),
    MenuManagementScreen(),
    TablesManagementScreen(),
    StaffManagementScreen(),
    AdminOrdersScreen(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<MenuProvider>().loadAllForAdmin();
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    return AppShell(
      header: SharedHeader(
        name: user?.fullName ?? 'Admin',
        email: user?.email ?? '',
        roleLabel: user?.role.label,
        trailing: IconButton(
          tooltip: 'Log out',
          icon: const Icon(Icons.logout, color: Colors.white),
          onPressed: () => context.read<AuthProvider>().logout(),
        ),
      ),
      body: IndexedStack(index: _index, children: _tabs),
      bottomNav: AnimatedBottomNav(
        index: _index,
        items: [
          for (int i = 0; i < _labels.length; i++)
            NavItem(icon: _icons[i], label: _labels[i]),
        ],
        onChanged: (i) => setState(() => _index = i),
      ),
    );
  }
}

/// Convenience typed color accessor used elsewhere in the admin tree.
class AdminAccents {
  AdminAccents._();
  static const Color brand = AppColors.primary;
}