/// Restaurant row (single-restaurant app per locked-in spec).
class Restaurant {
  const Restaurant({
    required this.id,
    required this.name,
    this.logoUrl,
    this.address,
    required this.menuQrToken,
  });

  final String id;
  final String name;
  final String? logoUrl;
  final String? address;

  /// Static "scan to enter the menu" QR token (restaurant-wide, not per-table).
  final String menuQrToken;

  factory Restaurant.fromJson(Map<String, dynamic> json) {
    return Restaurant(
      id: json['id'] as String,
      name: json['name'] as String,
      logoUrl: json['logoUrl'] as String?,
      address: json['address'] as String?,
      menuQrToken: json['menuQrToken'] as String,
    );
  }
}