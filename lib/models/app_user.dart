import 'user_role.dart';

/// User account per locked-in spec (4 roles). Customer fields (emailVerified,
/// menuShareToken), waiter fields (waiterStatus, waiterProfilePic), and
/// dispatcher fields (vehicleType, baseRate, perKmRate, avgDeliveryMinutes,
/// rating, totalDeliveries, dispatcherAvailability) are all nullable /
/// role-specific on this single `User` model.
class AppUser {
  const AppUser({
    required this.id,
    required this.email,
    required this.role,
    required this.fullName,
    this.phone,
    this.isActive = true,
    this.emailVerified = false,
    this.menuShareToken,
    // Waiter
    this.waiterStatus,
    this.waiterProfilePic,
    // Dispatcher
    this.vehicleType,
    this.baseRate,
    this.perKmRate,
    this.avgDeliveryMinutes,
    this.rating,
    this.totalDeliveries,
    this.dispatcherAvailability,
  });

  final String id;
  final String email;
  final UserRole role;
  final String fullName;
  final String? phone;
  final bool isActive;

  // Customer-only
  final bool emailVerified;
  final String? menuShareToken;

  // Waiter-only
  final WaiterStatus? waiterStatus;
  final String? waiterProfilePic;

  // Dispatcher-only
  final VehicleType? vehicleType;
  final double? baseRate;
  final double? perKmRate;
  final int? avgDeliveryMinutes;
  final double? rating;
  final int? totalDeliveries;
  final DispatcherAvailability? dispatcherAvailability;

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: json['id'] as String,
      email: json['email'] as String? ?? '',
      role: UserRole.fromString(json['role'] as String?),
      fullName: json['fullName'] as String? ?? '',
      phone: json['phone'] as String?,
      isActive: json['isActive'] as bool? ?? true,
      emailVerified: json['emailVerified'] as bool? ?? false,
      menuShareToken: json['menuShareToken'] as String?,
      waiterStatus: _waiterFromString(json['waiterStatus'] as String?),
      waiterProfilePic: json['waiterProfilePic'] as String?,
      vehicleType: _vehicleFromString(json['vehicleType'] as String?),
      baseRate: _asDouble(json['baseRate']),
      perKmRate: _asDouble(json['perKmRate']),
      avgDeliveryMinutes: _asInt(json['avgDeliveryMinutes']),
      rating: _asDouble(json['rating']),
      totalDeliveries: _asInt(json['totalDeliveries']),
      dispatcherAvailability:
          _availabilityFromString(json['dispatcherAvailability'] as String?),
    );
  }
}

double? _asDouble(Object? v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v);
  return null;
}

int? _asInt(Object? v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v);
  return null;
}

WaiterStatus? _waiterFromString(String? v) => switch (v) {
      'free' => WaiterStatus.free,
      'occupied' => WaiterStatus.occupied,
      'offline' => WaiterStatus.offline,
      _ => null,
    };

DispatcherAvailability? _availabilityFromString(String? v) => switch (v) {
      'available' => DispatcherAvailability.available,
      'busy' => DispatcherAvailability.busy,
      'offline' => DispatcherAvailability.offline,
      _ => null,
    };

VehicleType? _vehicleFromString(String? v) => switch (v) {
      'bicycle' => VehicleType.bicycle,
      'motorcycle' => VehicleType.motorcycle,
      'car' => VehicleType.car,
      _ => null,
    };