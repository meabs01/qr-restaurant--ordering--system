import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/user_role.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/restaurant_provider.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/cart_icon_button.dart';
import '../../widgets/melodian_toast.dart';
import 'account_screen.dart';
import 'customer_dashboard_tab.dart';
import 'menu_browse_screen.dart';
import 'order_history_screen.dart';
import 'public_tracker_screen.dart';
import 'qr_scanner_screen.dart';

/// Customer home shell: a branded header + an IndexedStack of four tabs
/// (Home, Menu, Orders, Account) with a center "Scan" button in the bottom
/// nav. Tabs stay mounted so each preserves its scroll/state.
class CustomerShellScreen extends StatefulWidget {
  const CustomerShellScreen({super.key});

  @override
  State<CustomerShellScreen> createState() => _CustomerShellScreenState();
}

class _CustomerShellScreenState extends State<CustomerShellScreen> {
  int _index = 0;

  static const _scanButtonIndex = 2; // center slot in the nav

  // Tabs are built lazily but cached via IndexedStack semantics — they stay
  // mounted so their scroll positions and form state survive tab switches.
  late final List<Widget> _tabs;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().user;
    final name = user?.fullName ?? 'Guest';
    _tabs = [
      CustomerDashboardTab(
        name: name,
        onScan: _scanTable,
        onDelivery: _startDelivery,
        onBrowse: () => _goTo(1),
        onTrack: _trackOrder,
        onOrders: () => _goTo(2),
      ),
      const MenuBrowseScreen(embedded: true),
      const OrderHistoryScreen(embedded: true),
      const AccountScreen(),
    ];
  }

  void _goTo(int i) => setState(() => _index = i);

  Future<void> _scanTable() async {
    final token = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const QrScannerScreen(
        title: 'Scan table QR',
        hint: 'Point the camera at the QR code on your table.',
      )),
    );
    if (token == null || !mounted) return;
    final restaurant = context.read<RestaurantProvider>();
    await restaurant.resolveScannedTable(token);
    if (!mounted) return;
    if (restaurant.scannedTable == null) {
      showMelodianToast(context, 'That QR code is not a valid table',
          type: ToastType.error);
      return;
    }
    context
        .read<CartProvider>()
        .setTableId(restaurant.scannedTable?.id);
    setState(() => _index = 1); // jump to the Menu tab
  }

  void _startDelivery() {
    context.read<RestaurantProvider>().clearScannedTable();
    context.read<CartProvider>().startDelivery();
    setState(() => _index = 1);
  }

  Future<void> _trackOrder() async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => const PublicTrackerScreen(),
    ));
  }

  Future<void> _onNavTap(int i) async {
    if (i == _scanButtonIndex) {
      await _scanTable();
      return;
    }
    // Map nav slots (which include the center button) to tab indices.
    final tabIndex = i < _scanButtonIndex ? i : i - 1;
    _goTo(tabIndex);
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final role = user?.role ?? UserRole.customer;
    return AppShell(
      backgroundColor: const Color(0xFFF6F7F9),
      header: SharedHeader(
        name: user?.fullName ?? 'Guest',
        email: user?.email ?? '',
        roleLabel: role.label,
        trailing: const Padding(
          padding: EdgeInsets.only(left: 4),
          child: CartIconButton(color: Colors.white),
        ),
      ),
      body: IndexedStack(index: _index, children: _tabs),
      bottomNav: AnimatedBottomNav(
        index: _navIndex,
        items: const [
          NavItem(icon: Icons.home_rounded, label: 'Home'),
          NavItem(icon: Icons.restaurant_menu_rounded, label: 'Menu'),
          NavItem(icon: Icons.qr_code_scanner_rounded, label: 'Scan', isCenter: true),
          NavItem(icon: Icons.receipt_long_rounded, label: 'Orders'),
          NavItem(icon: Icons.person_rounded, label: 'Account'),
        ],
        onChanged: _onNavTap,
      ),
    );
  }

  /// Current nav-bar slot, accounting for the inserted center button.
  int get _navIndex {
    if (_index < _scanButtonIndex) return _index;
    return _index + 1;
  }
}