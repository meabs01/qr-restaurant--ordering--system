import 'user_role.dart';

/// Waiter summary shown to customers at checkout (in_restaurant flow).
/// Backed by the `users` table — waiter is a role, not a separate table.
class WaiterInfo {
  const WaiterInfo({
    required this.id,
    required this.fullName,
    required this.status,
    this.profilePic,
  });

  final String id;
  final String fullName;
  final WaiterStatus status;
  final String? profilePic;

  factory WaiterInfo.fromJson(Map<String, dynamic> json) {
    return WaiterInfo(
      id: json['id'] as String,
      fullName: json['fullName'] as String? ?? '',
      status: _statusFromString(json['status'] as String?),
      profilePic: json['profilePic'] as String?,
    );
  }
}

WaiterStatus _statusFromString(String? v) => switch (v) {
      'free' => WaiterStatus.free,
      'occupied' => WaiterStatus.occupied,
      _ => WaiterStatus.offline,
    };

/// Dispatcher summary shown to customers at checkout (remote flow).
class DispatcherInfo {
  const DispatcherInfo({
    required this.id,
    required this.fullName,
    required this.availability,
    required this.vehicleType,
    required this.baseRate,
    required this.perKmRate,
    required this.avgDeliveryMinutes,
    required this.rating,
    required this.totalDeliveries,
  });

  final String id;
  final String fullName;
  final DispatcherAvailability availability;
  final VehicleType? vehicleType;
  final double baseRate;
  final double perKmRate;
  final int avgDeliveryMinutes;
  final double rating;
  final int totalDeliveries;

  /// Quote the customer will see, before knowing the exact distance.
  double estimateCost({required double distanceKm}) {
    return baseRate + (perKmRate * distanceKm);
  }

  factory DispatcherInfo.fromJson(Map<String, dynamic> json) {
    double toDouble(Object? v) => switch (v) {
          num() => v.toDouble(),
          String() => double.tryParse(v) ?? 0,
          _ => 0,
        };
    return DispatcherInfo(
      id: json['id'] as String,
      fullName: json['fullName'] as String? ?? '',
      availability: _availFromString(json['availability'] as String?),
      vehicleType: _vehicleFromString(json['vehicleType'] as String?),
      baseRate: toDouble(json['baseRate']),
      perKmRate: toDouble(json['perKmRate']),
      avgDeliveryMinutes: (json['avgDeliveryMinutes'] as num?)?.toInt() ?? 30,
      rating: toDouble(json['rating']),
      totalDeliveries: (json['totalDeliveries'] as num?)?.toInt() ?? 0,
    );
  }
}

DispatcherAvailability _availFromString(String? v) => switch (v) {
      'available' => DispatcherAvailability.available,
      'busy' => DispatcherAvailability.busy,
      _ => DispatcherAvailability.offline,
    };

VehicleType? _vehicleFromString(String? v) => switch (v) {
      'bicycle' => VehicleType.bicycle,
      'motorcycle' => VehicleType.motorcycle,
      'car' => VehicleType.car,
      _ => null,
    };

/// A physical table in the restaurant. The QR token encodes the table label.
class RestaurantTable {
  const RestaurantTable({
    required this.id,
    required this.restaurantId,
    required this.label,
    required this.qrToken,
    this.isActive = true,
  });

  final String id;
  final String restaurantId;
  final String label;
  final String qrToken;
  final bool isActive;

  factory RestaurantTable.fromJson(Map<String, dynamic> json) {
    return RestaurantTable(
      id: json['id'] as String,
      restaurantId: json['restaurantId'] as String,
      label: json['label'] as String,
      qrToken: json['qrToken'] as String,
      isActive: json['isActive'] as bool? ?? true,
    );
  }
}