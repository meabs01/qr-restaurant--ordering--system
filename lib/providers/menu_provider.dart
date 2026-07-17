import 'package:flutter/foundation.dart';
import 'dart:io';

import '../models/menu_item.dart';
import '../repositories/http_menu_repository.dart';

class MenuProvider extends ChangeNotifier {
  MenuProvider(this._repo);
  final HttpMenuRepository _repo;

  List<MenuItem> _items = [];
  bool _isLoading = false;
  String? _error;

  List<MenuItem> get items => List.unmodifiable(_items);
  bool get isLoading => _isLoading;
  String? get error => _error;

  List<MenuItem> availableItems() =>
      _items.where((m) => m.available && m.stock > 0).toList();

  List<String> categories() {
    final set = <String>{};
    for (final m in _items) {
      if (m.category != null && m.category!.isNotEmpty) set.add(m.category!);
    }
    final list = set.toList()..sort();
    return list;
  }

  Future<void> loadAvailable() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _items = await _repo.listAvailable();
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadAllForAdmin() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _items = await _repo.listAllForAdmin();
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<MenuItem> create({
    required String name,
    required double price,
    String? description,
    String? imageUrl,
    String? category,
    bool available = true,
    int stock = 0,
    int lowStockThreshold = 5,
  }) async {
    final created = await _repo.create(
      name: name,
      price: price,
      description: description,
      imageUrl: imageUrl,
      category: category,
      available: available,
      stock: stock,
      lowStockThreshold: lowStockThreshold,
    );
    _items = [..._items, created];
    notifyListeners();
    return created;
  }

  Future<MenuItem> update(String id, Map<String, dynamic> patch) async {
    final updated = await _repo.update(id, patch);
    final i = _items.indexWhere((m) => m.id == id);
    if (i >= 0) {
      _items = [..._items]..[i] = updated;
    } else {
      _items = [..._items, updated];
    }
    notifyListeners();
    return updated;
  }

  Future<void> remove(String id) async {
    await _repo.delete(id);
    _items = _items.where((m) => m.id != id).toList();
    notifyListeners();
  }

  /// Upload an image file and return the relative URL to store on an item.
  Future<String> uploadImage(File file) {
    return _repo.uploadImage(file);
  }
}