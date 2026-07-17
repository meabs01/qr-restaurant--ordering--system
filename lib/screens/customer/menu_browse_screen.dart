import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../models/menu_item.dart';
import '../../providers/cart_provider.dart';
import '../../providers/menu_provider.dart';
import '../../providers/restaurant_provider.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/cart_icon_button.dart';
import '../../widgets/menu_image.dart';
import '../../widgets/melodian_toast.dart';

/// Customer menu browse (in-restaurant). Pulls available items, groups by
/// category, attaches the scanned table to the cart on first add.
///
/// When [embedded] is true the screen omits its own Scaffold chrome (it's
/// rendered as a tab inside the customer shell). Standalone mode keeps the
/// branded AppBar for deep links.
class MenuBrowseScreen extends StatefulWidget {
  const MenuBrowseScreen({super.key, this.embedded = false});
  final bool embedded;

  @override
  State<MenuBrowseScreen> createState() => _MenuBrowseScreenState();
}

class _MenuBrowseScreenState extends State<MenuBrowseScreen> {
  String? _activeCategory;
  final _searchController = TextEditingController();
  String _search = '';

  // Filter-sheet state
  final Set<String> _selectedCategories = {};
  bool _inStockOnly = true;
  _SortMode _sort = _SortMode.name;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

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

    var visible = _inStockOnly ? menu.availableItems() : menu.items;
    if (_search.trim().isNotEmpty) {
      final q = _search.trim().toLowerCase();
      visible = visible
          .where((m) =>
              m.name.toLowerCase().contains(q) ||
              (m.description?.toLowerCase().contains(q) ?? false) ||
              (m.category?.toLowerCase().contains(q) ?? false))
          .toList();
    }
    if (_selectedCategories.isNotEmpty) {
      visible = visible
          .where((m) => _selectedCategories.contains(m.category ?? 'Other'))
          .toList();
    }
    switch (_sort) {
      case _SortMode.name:
        visible = [...visible]..sort((a, b) => a.name.compareTo(b.name));
      case _SortMode.priceAsc:
        visible = [...visible]..sort((a, b) => a.price.compareTo(b.price));
      case _SortMode.priceDesc:
        visible = [...visible]..sort((a, b) => b.price.compareTo(a.price));
    }

    final byCategory = <String, List<MenuItem>>{};
    for (final item in visible) {
      final key = item.category ?? 'Other';
      byCategory.putIfAbsent(key, () => []).add(item);
    }
    final categories = byCategory.keys.toList()..sort();

    final body = Column(
      children: [
        if (table != null)
          Container(
            width: double.infinity,
            color: Theme.of(context).colorScheme.primaryContainer,
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
            child: Text('Ordering for ${table.label}',
                style: Theme.of(context).textTheme.bodyMedium),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
          child: Row(
            children: [
              Expanded(child: _searchField()),
              IconButton(
                tooltip: 'Filters',
                icon: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    const Icon(Icons.tune, size: 22),
                    if (_selectedCategories.isNotEmpty ||
                        !_inStockOnly ||
                        _sort != _SortMode.name)
                      Positioned(
                        right: -2,
                        top: -2,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
                onPressed: () => _openFilters(context, menu),
              ),
            ],
          ),
        ),
        if (visible.isEmpty && _search.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Center(
              child: Text('No dishes match "${_search.trim()}".',
                  style: const TextStyle(color: Colors.grey)),
            ),
          ),
        if (visible.isEmpty && _search.trim().isEmpty && !menu.isLoading)
          Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Center(
              child: Text(
                _selectedCategories.isNotEmpty
                    ? 'No dishes match your filters.'
                    : (menu.error != null
                        ? menu.error!
                        : 'No menu items available.'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.grey),
              ),
            ),
          ),
        if (categories.isNotEmpty)
          SizedBox(
            height: 46,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              scrollDirection: Axis.horizontal,
              itemCount: categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final c = categories[i];
                final selected =
                    c == _activeCategory || (_activeCategory == null && i == 0);
                return _CategoryPill(
                  label: c,
                  selected: selected,
                  onTap: () =>
                      setState(() => _activeCategory = selected ? null : c),
                );
              },
            ),
          ),
        Expanded(
          child: menu.isLoading && visible.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: menu.loadAvailable,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                    children: [
                      for (final category in (_activeCategory != null
                          ? [_activeCategory!]
                          : categories))
                        _CategorySection(
                          title: category,
                          items: byCategory[category] ?? const [],
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );

    if (widget.embedded) {
      // Rendered as a tab inside the customer shell — the shell owns the
      // branded header, so this tab is body-only.
      return Material(
        color: const Color(0xFFF6F7F9),
        child: body,
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const BrandLogo(),
        actions: const [CartIconButton()],
      ),
      body: body,
    );
  }

  Widget _searchField() {
    return TextField(
      controller: _searchController,
      onChanged: (v) => setState(() => _search = v),
      decoration: InputDecoration(
        hintText: 'Search dishes…',
        prefixIcon: const Icon(Icons.search, size: 20),
        suffixIcon: _search.isEmpty
            ? null
            : IconButton(
                icon: const Icon(Icons.clear, size: 18),
                onPressed: () {
                  _searchController.clear();
                  setState(() => _search = '');
                },
              ),
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  void _openFilters(BuildContext context, MenuProvider menu) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => _FilterSheet(
        allCategories: menu.categories(),
        selected: Set.of(_selectedCategories),
        inStockOnly: _inStockOnly,
        sort: _sort,
        onApply: (cats, inStock, sort) {
          setState(() {
            _selectedCategories
              ..clear()
              ..addAll(cats);
            _inStockOnly = inStock;
            _sort = sort;
          });
        },
      ),
    );
  }
}

enum _SortMode { name, priceAsc, priceDesc }

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({
    required this.allCategories,
    required this.selected,
    required this.inStockOnly,
    required this.sort,
    required this.onApply,
  });

  final List<String> allCategories;
  final Set<String> selected;
  final bool inStockOnly;
  final _SortMode sort;
  final void Function(Set<String> cats, bool inStock, _SortMode sort) onApply;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late Set<String> _cats;
  late bool _inStock;
  late _SortMode _sort;

  @override
  void initState() {
    super.initState();
    _cats = Set.of(widget.selected);
    _inStock = widget.inStockOnly;
    _sort = widget.sort;
  }

  @override
  Widget build(BuildContext context) {
    return StatefulBuilder(
      builder: (context, set) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Row(
                  children: [
                    const Text('Filters',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w700)),
                    const Spacer(),
                    TextButton(
                      onPressed: () => set(() {
                        _cats.clear();
                        _inStock = true;
                        _sort = _SortMode.name;
                      }),
                      child: const Text('Reset'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text('Sort by',
                    style: TextStyle(
                        color: AppColors.textLight,
                        fontSize: 12,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final s in _SortMode.values)
                      ChoiceChip(
                        label: Text(_sortLabel(s)),
                        selected: _sort == s,
                        selectedColor: AppColors.primary,
                        labelStyle: TextStyle(
                          color: _sort == s ? Colors.white : AppColors.textDark,
                        ),
                        onSelected: (_) => set(() => _sort = s),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Text('In stock only',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    const Spacer(),
                    Switch(
                      value: _inStock,
                      activeThumbColor: AppColors.primary,
                      onChanged: (v) => set(() => _inStock = v),
                    ),
                  ],
                ),
                if (widget.allCategories.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  const Text('Categories',
                      style: TextStyle(
                          color: AppColors.textLight,
                          fontSize: 12,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final c in widget.allCategories)
                        FilterChip(
                          label: Text(c),
                          selected: _cats.contains(c),
                          selectedColor: AppColors.primary,
                          labelStyle: TextStyle(
                            color: _cats.contains(c)
                                ? Colors.white
                                : AppColors.textDark,
                          ),
                          onSelected: (sel) => set(() {
                            if (sel) {
                              _cats.add(c);
                            } else {
                              _cats.remove(c);
                            }
                          }),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 20),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: () {
                    widget.onApply(_cats, _inStock, _sort);
                    Navigator.of(context).pop();
                  },
                  child: const Text('Apply filters'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _sortLabel(_SortMode s) => switch (s) {
        _SortMode.name => 'Name (A–Z)',
        _SortMode.priceAsc => 'Price: low → high',
        _SortMode.priceDesc => 'Price: high → low',
      };
}

class _CategoryPill extends StatelessWidget {
  const _CategoryPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : AppColors.textDark,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            fontSize: 13,
          ),
        ),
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
        leading: MenuImage(url: item.imageUrl, size: 48, radius: 10),
        title: Text(item.name),
        subtitle: Text(
          '${item.description ?? ''}\n₦${item.price.toStringAsFixed(2)}  •  Stock: ${item.stock}',
        ),
        isThreeLine: item.description != null,
        trailing: IconButton(
          icon: const Icon(Icons.add_circle),
          onPressed: () {
            cart.addItem(item);
            showMelodianToast(
              context,
              '${item.name} added to cart',
              type: ToastType.success,
            );
          },
        ),
      ),
    );
  }
}