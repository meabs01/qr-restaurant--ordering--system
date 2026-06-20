enum UserRole {
  customer('customer', 'Customer', '/customer'),
  admin('admin', 'Admin', '/admin'),
  deliveryAgent('delivery_agent', 'Delivery Agent', '/delivery');

  const UserRole(this.value, this.label, this.homeRoute);

  final String value;
  final String label;
  final String homeRoute;

  static UserRole fromString(String? value) {
    switch (value) {
      case 'admin':
        return UserRole.admin;
      case 'delivery':
      case 'delivery_agent':
      case 'agent':
        return UserRole.deliveryAgent;
      case 'customer':
      default:
        return UserRole.customer;
    }
  }
}
