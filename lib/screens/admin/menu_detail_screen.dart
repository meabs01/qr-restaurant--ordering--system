import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../models/menu_item.dart';
import '../../providers/menu_provider.dart';
import '../../repositories/http_menu_repository.dart';
import '../../widgets/menu_image.dart';

/// Admin food details: edit fields, upload / change the image, save, and
/// (when editing an existing item) delete. Image is OPTIONAL — leave the
/// area untouched to keep the current image (or have none).
class MenuDetailScreen extends StatefulWidget {
  const MenuDetailScreen({super.key, this.item});
  final MenuItem? item;

  @override
  State<MenuDetailScreen> createState() => _MenuDetailScreenState();
}

class _MenuDetailScreenState extends State<MenuDetailScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _price;
  late final TextEditingController _description;
  late final TextEditingController _category;
  late final TextEditingController _stock;
  late final TextEditingController _low;
  late bool _available;

  String? _imageUrl; // current / freshly picked URL
  File? _pickedFile; // local file awaiting upload
  String? _pickedName; // original filename from the picker (for content-type)
  String? _pickedMime; // mime type from the picker (for content-type)
  bool _saving = false;
  bool _uploading = false;
  bool _deleting = false;

  @override
  void initState() {
    super.initState();
    final e = widget.item;
    _name = TextEditingController(text: e?.name ?? '');
    _price = TextEditingController(text: e == null ? '' : e.price.toString());
    _description = TextEditingController(text: e?.description ?? '');
    _category = TextEditingController(text: e?.category ?? '');
    _stock = TextEditingController(text: e == null ? '0' : e.stock.toString());
    _low = TextEditingController(
        text: e == null ? '5' : e.lowStockThreshold.toString());
    _available = e?.available ?? true;
    _imageUrl = e?.imageUrl;
  }

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _description.dispose();
    _category.dispose();
    _stock.dispose();
    _low.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final XFile? picked =
        await picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (picked == null || !mounted) return;
    setState(() {
      _pickedFile = File(picked.path);
      _pickedName = picked.name;
      _pickedMime = picked.mimeType;
    });
    // Upload immediately so the preview matches the saved URL.
    await _uploadPendingImage();
  }

  Future<void> _uploadPendingImage() async {
    final file = _pickedFile;
    if (file == null) return;
    setState(() => _uploading = true);
    try {
      final repo = context.read<HttpMenuRepository>();
      final url = await repo.uploadImage(
        file,
        filename: _pickedName,
        mimeType: _pickedMime,
      );
      if (!mounted) return;
      setState(() {
        _imageUrl = url;
        _pickedFile = null; // uploaded
        _pickedName = null;
        _pickedMime = null;
      });
    } catch (e) {
      if (mounted) _toast('Image upload failed: $e');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      // If user picked an image but didn't finish uploading, finish first.
      if (_pickedFile != null) await _uploadPendingImage();
      if (!mounted) return;
      final provider = context.read<MenuProvider>();
      final price = double.parse(_price.text.trim());
      final stock = int.tryParse(_stock.text.trim()) ?? 0;
      final low = int.tryParse(_low.text.trim()) ?? 5;
      if (widget.item == null) {
        await provider.create(
          name: _name.text.trim(),
          price: price,
          description: _description.text.trim().isEmpty
              ? null
              : _description.text.trim(),
          imageUrl: _imageUrl,
          category: _category.text.trim().isEmpty ? null : _category.text.trim(),
          available: _available,
          stock: stock,
          lowStockThreshold: low,
        );
      } else {
        await provider.update(widget.item!.id, {
          'name': _name.text.trim(),
          'price': price,
          'description': _description.text.trim().isEmpty
              ? null
              : _description.text.trim(),
          'imageUrl': _imageUrl,
          'category': _category.text.trim().isEmpty ? null : _category.text.trim(),
          'available': _available,
          'stock': stock,
          'lowStockThreshold': low,
        });
      }
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) _toast('$e');
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete item?'),
        content: Text(
            'Remove "${widget.item!.name}" from the menu? This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _deleting = true);
    try {
      await context.read<MenuProvider>().remove(widget.item!.id);
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) _toast('$e');
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.item != null;
    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F9),
      appBar: AppBar(
        title: Text(isEdit ? 'Edit item' : 'Add item'),
        backgroundColor: Colors.white,
        foregroundColor: AppColors.textDark,
        elevation: 0,
        actions: [
          if (isEdit)
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              onPressed: _deleting ? null : _delete,
            ),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _ImagePicker(
              imageUrl: _imageUrl,
              picked: _pickedFile != null,
              uploading: _uploading,
              onTap: _saving || _deleting ? null : _pickImage,
            ),
            const SizedBox(height: 16),
            const _Label('Name'),
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(border: OutlineInputBorder()),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Name is required'
                  : null,
            ),
            const SizedBox(height: 12),
            const _Label('Price (₦)'),
            TextFormField(
              controller: _price,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(border: OutlineInputBorder()),
              validator: (v) {
                final d = double.tryParse(v?.trim() ?? '');
                if (d == null || d < 0) return 'Enter a non-negative number';
                return null;
              },
            ),
            const SizedBox(height: 12),
            const _Label('Description (optional)'),
            TextFormField(
              controller: _description,
              maxLines: 2,
              decoration: const InputDecoration(border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            const _Label('Category (optional)'),
            TextFormField(
              controller: _category,
              decoration: const InputDecoration(
                  hintText: 'e.g. Mains, Drinks',
                  border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _Label('Stock'),
                      TextFormField(
                        controller: _stock,
                        keyboardType: TextInputType.number,
                        decoration:
                            const InputDecoration(border: OutlineInputBorder()),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _Label('Low-stock at'),
                      TextFormField(
                        controller: _low,
                        keyboardType: TextInputType.number,
                        decoration:
                            const InputDecoration(border: OutlineInputBorder()),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SwitchListTile.adaptive(
              value: _available,
              onChanged: (v) => setState(() => _available = v),
              title: const Text('Available to customers'),
              activeTrackColor: AppColors.primary,
              activeThumbColor: Colors.white,
              contentPadding: EdgeInsets.zero,
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: _saving || _uploading || _deleting ? null : _save,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.save),
                label: Text(_saving
                    ? 'Saving…'
                    : (isEdit ? 'Save changes' : 'Add to menu')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 6),
        child: Text(text,
            style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textLight)),
      );
}

/// Image picker tile. Shows the current image (or picked file preview),
/// an edit overlay, and an uploading spinner. Image is optional.
class _ImagePicker extends StatelessWidget {
  const _ImagePicker({
    required this.imageUrl,
    required this.picked,
    required this.uploading,
    required this.onTap,
  });

  final String? imageUrl;
  final bool picked;
  final bool uploading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Stack(
        alignment: Alignment.bottomRight,
        children: [
          Container(
            width: 180,
            height: 180,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: imageUrl != null
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: MenuImage(url: imageUrl, size: 180, radius: 18),
                  )
                : Container(
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.image_outlined,
                            size: 56, color: AppColors.primary),
                        SizedBox(height: 6),
                        Text('Add photo (optional)',
                            style: TextStyle(color: AppColors.textLight)),
                      ],
                    ),
                  ),
          ),
          if (uploading)
            const Positioned.fill(
              child: ColoredBox(
                color: Color(0x88000000),
                child: Center(
                    child: CircularProgressIndicator(color: Colors.white)),
              ),
            ),
          if (onTap != null)
            Positioned(
              right: 8,
              bottom: 8,
              child: Material(
                color: AppColors.primary,
                shape: const CircleBorder(),
                elevation: 2,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: onTap,
                  child: const Padding(
                    padding: EdgeInsets.all(10),
                    child: Icon(Icons.edit, color: Colors.white, size: 18),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
