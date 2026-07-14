enum UserRole {
  customer,
  admin,
  dispatcher,
  waiter;

  String get value => switch (this) {
        UserRole.customer => 'customer',
        UserRole.admin => 'admin',
        UserRole.dispatcher => 'dispatcher',
        UserRole.waiter => 'waiter',
      };

  String get label => switch (this) {
        UserRole.customer => 'Customer',
        UserRole.admin => 'Admin',
        UserRole.dispatcher => 'Dispatcher',
        UserRole.waiter => 'Waiter',
      };

  static UserRole fromString(String? value) => switch (value) {
        'admin' => UserRole.admin,
        'dispatcher' => UserRole.dispatcher,
        'waiter' => UserRole.waiter,
        'customer' => UserRole.customer,
        _ => UserRole.customer,
      };
}

enum WaiterStatus { free, occupied, offline; String get value => name; }
enum DispatcherAvailability { available, busy, offline; String get value => name; }
enum VehicleType { bicycle, motorcycle, car; String get value => name; }