import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/menu_item.dart';
import '../../providers/cart_provider.dart';
import '../../providers/menu_provider.dart';
import '../../providers/restaurant_provider.dart';
import '../../widgets/brand_logo.dart';
import 'cart_screen.dart';

/// Customer menu browse (in-restaurant). Pulls available items, groups by
/// category, attaches the scanned table to the cart on first add.
class MenuBrowseScreen extends StatefulWidget {
  const MenuBrowseScreen({super.key});
  @override
  State<MenuBrowseScreen> createState() => _MenuBrowseScreenState();
}

class _MenuBrowseScreenState extends State<MenuBrowseScreen> {
  String? _activeCategory;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final menu = context.read<MenuProvider>();
      if (menu.items.isEmpty) menu.loadAvailable();
      // Attach scanned table to the cart so the order gets the right tableId.
      final table = context.read<RestaurantProvider>().scannedTable;
      if (table != null) {
        context.read<CartProvider>().setTableId(table.id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final menu = context.watch<MenuProvider>();
    final table = context.watch<RestaurantProvider>().scannedTable;

    final visible = menu.availableItems();
    final byCategory = <String, List<MenuItem>>{};
    for (final item in visible) {
      final key = item.category ?? 'Other';
      byCategory.putIfAbsent(key, () => []).add(item);
    }
    final categories = byCategory.keys.toList()..sort();

    return Scaffold(
      appBar: AppBar(
        title: const BrandLogo(),
        actions: [
          IconButton(
            tooltip: 'Cart',
            icon: const Icon(Icons.shopping_cart_outlined),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const CartScreen(),
            )),
          ),
        ],
      ),
      body: Column(
        children: [
          if (table != null)
            Container(
              width: double.infinity,
              color: Theme.of(context).colorScheme.primaryContainer,
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
              child: Text('Ordering for ${table.label}',
                  style: Theme.of(context).textTheme.bodyMedium),
            ),
          if (menu.isLoading && visible.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (menu.error != null && visible.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Center(child: Text(menu.error!)),
            ),
          if (categories.isNotEmpty)
            SizedBox(
              height: 48,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                scrollDirection: Axis.horizontal,
                itemCount: categories.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final c = categories[i];
                  final selected = c == _activeCategory || (_activeCategory == null && i == 0);
                  return ChoiceChip(
                    label: Text(c),
                    selected: selected,
                    onSelected: (_) => setState(() => _activeCategory = c),
                  );
                },
              ),
            ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: menu.loadAvailable,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  for (final category in (_activeCategory != null ? [_activeCategory!] : categories))
                    _CategorySection(
                      title: category,
                      items: byCategory[category] ?? const [],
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

class _CategorySection extends StatelessWidget {
  const _CategorySection({required this.title, required this.items});
  final String title;
  final List<MenuItem> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        for (final item in items) _ItemTile(item: item),
      ],
    );
  }
}

class _ItemTile extends StatelessWidget {
  const _ItemTile({required this.item});
  final MenuItem item;

  @override
  Widget build(BuildContext context) {
    final cart = context.read<CartProvider>();
    return Card(
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.fastfood)),
        title: Text(item.name),
        subtitle: Text(
          '${item.description ?? ''}\n₦${item.price.toStringAsFixed(2)}  •  Stock: ${item.stock}',
        ),
        isThreeLine: item.description != null,
        trailing: IconButton(
          icon: const Icon(Icons.add_circle),
          onPressed: () {
            cart.addItem(item);
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('${item.name} added'), duration: const Duration(seconds: 1)),
            );
          },
        ),
      ),
    );
  }
}