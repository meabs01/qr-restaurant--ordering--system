/// Menu item per locked-in spec. Includes `stock` (atomic decrement on
/// order placement) and `lowStockThreshold` for admin warnings.
class MenuItem {
  const MenuItem({
    required this.id,
    required this.restaurantId,
    required this.name,
    this.description,
    required this.price,
    this.imageUrl,
    this.category,
    this.available = true,
    this.stock = 0,
    this.lowStockThreshold = 5,
  });

  final String id;
  final String restaurantId;
  final String name;
  final String? description;
  final double price;
  final String? imageUrl;
  final String? category;
  final bool available;
  final int stock;
  final int lowStockThreshold;

  bool get isInStock => stock > 0 && available;
  bool get isLowStock => stock > 0 && stock <= lowStockThreshold;

  factory MenuItem.fromJson(Map<String, dynamic> json) {
    return MenuItem(
      id: json['id'] as String,
      restaurantId: json['restaurantId'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      price: _toDouble(json['price']),
      imageUrl: json['imageUrl'] as String?,
      category: json['category'] as String?,
      available: json['available'] as bool? ?? true,
      stock: (json['stock'] as num?)?.toInt() ?? 0,
      lowStockThreshold: (json['lowStockThreshold'] as num?)?.toInt() ?? 5,
    );
  }
}

double _toDouble(Object? v) => switch (v) {
      num() => v.toDouble(),
      String() => double.tryParse(v) ?? 0,
      _ => 0,
    };