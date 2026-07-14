import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/menu_item.dart';
import '../../providers/menu_provider.dart';
import '../../widgets/primary_button.dart';

class MenuManagementScreen extends StatelessWidget {
  const MenuManagementScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Menu')),
      body: Consumer<MenuProvider>(
        builder: (context, provider, _) {
          if (provider.isLoading && provider.items.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (provider.error != null) {
            return Center(child: Text(provider.error!));
          }
          return RefreshIndicator(
            onRefresh: provider.loadAllForAdmin,
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: provider.items.length,
              separatorBuilder: (_, __) => const Divider(height: 0),
              itemBuilder: (_, i) => _MenuRow(item: provider.items[i]),
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showEditSheet(context, null),
        icon: const Icon(Icons.add),
        label: const Text('Add item'),
      ),
    );
  }

  Future<void> _showEditSheet(BuildContext context, MenuItem? existing) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: _EditMenuSheet(existing: existing),
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.item});
  final MenuItem item;

  @override
  Widget build(BuildContext context) {
    final provider = context.read<MenuProvider>();
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: item.isInStock
            ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.1)
            : Colors.grey.shade300,
        child: const Icon(Icons.fastfood),
      ),
      title: Text(item.name),
      subtitle: Text(
        '₦${item.price.toStringAsFixed(2)}  •  '
        'Stock: ${item.stock}${item.isLowStock ? "  •  LOW" : ""}'
        '${item.available ? "" : "  •  HIDDEN"}',
      ),
      trailing: PopupMenuButton<String>(
        onSelected: (action) async {
          if (action == 'edit') {
            await showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) => Padding(
                padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
                child: _EditMenuSheet(existing: item),
              ),
            );
          } else if (action == 'toggle') {
            await provider.update(item.id, {'available': !item.available});
          } else if (action == 'delete') {
            final ok = await showDialog<bool>(
              context: context,
              builder: (_) => AlertDialog(
                title: const Text('Delete item?'),
                content: Text('Remove "${item.name}" from the menu? This cannot be undone.'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                  FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
                ],
              ),
            );
            if (ok ?? false) {
              await provider.remove(item.id);
            }
          }
        },
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'edit', child: Text('Edit')),
          PopupMenuItem(value: 'toggle', child: Text('Toggle availability')),
          PopupMenuItem(value: 'delete', child: Text('Delete')),
        ],
      ),
    );
  }
}

class _EditMenuSheet extends StatefulWidget {
  const _EditMenuSheet({this.existing});
  final MenuItem? existing;

  @override
  State<_EditMenuSheet> createState() => _EditMenuSheetState();
}

class _EditMenuSheetState extends State<_EditMenuSheet> {
  final _name = TextEditingController();
  final _price = TextEditingController();
  final _description = TextEditingController();
  final _category = TextEditingController();
  final _imageUrl = TextEditingController();
  final _stock = TextEditingController(text: '0');
  final _lowStockThreshold = TextEditingController(text: '5');
  bool _available = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _name.text = e.name;
      _price.text = e.price.toString();
      _description.text = e.description ?? '';
      _category.text = e.category ?? '';
      _imageUrl.text = e.imageUrl ?? '';
      _stock.text = e.stock.toString();
      _lowStockThreshold.text = e.lowStockThreshold.toString();
      _available = e.available;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _description.dispose();
    _category.dispose();
    _imageUrl.dispose();
    _stock.dispose();
    _lowStockThreshold.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final price = double.tryParse(_price.text.trim());
    if (_name.text.trim().isEmpty || price == null || price < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Name and a non-negative price are required.')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final provider = context.read<MenuProvider>();
      final stock = int.tryParse(_stock.text.trim()) ?? 0;
      final low = int.tryParse(_lowStockThreshold.text.trim()) ?? 5;
      final fields = {
        'name': _name.text.trim(),
        'description': _description.text.trim().isEmpty ? null : _description.text.trim(),
        'price': price,
        'imageUrl': _imageUrl.text.trim().isEmpty ? null : _imageUrl.text.trim(),
        'category': _category.text.trim().isEmpty ? null : _category.text.trim(),
        'available': _available,
        'stock': stock,
        'lowStockThreshold': low,
      };
      if (widget.existing == null) {
        await provider.create(
          name: fields['name'] as String,
          price: price,
          description: fields['description'] as String?,
          imageUrl: fields['imageUrl'] as String?,
          category: fields['category'] as String?,
          available: _available,
          stock: stock,
          lowStockThreshold: low,
        );
      } else {
        await provider.update(widget.existing!.id, fields);
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(widget.existing == null ? 'Add menu item' : 'Edit ${widget.existing!.name}',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          TextField(controller: _name, decoration: const InputDecoration(labelText: 'Name')),
          const SizedBox(height: 8),
          TextField(
            controller: _price,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Price (₦)'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _description,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Description'),
          ),
          const SizedBox(height: 8),
          TextField(controller: _category, decoration: const InputDecoration(labelText: 'Category')),
          const SizedBox(height: 8),
          TextField(
            controller: _imageUrl,
            decoration: const InputDecoration(
              labelText: 'Image URL (Supabase Storage public URL)',
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _stock,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Stock'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _lowStockThreshold,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Low-stock at'),
                ),
              ),
            ],
          ),
          SwitchListTile(
            value: _available,
            onChanged: (v) => setState(() => _available = v),
            title: const Text('Available'),
          ),
          const SizedBox(height: 8),
          PrimaryButton(
            text: _saving ? 'Saving…' : 'Save',
            onPressed: _saving ? null : _save,
          ),
        ],
      ),
    );
  }
}