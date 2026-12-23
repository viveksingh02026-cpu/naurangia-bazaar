enum UserRole {
  admin('admin'),
  seller('seller'),
  customer('customer');

  const UserRole(this.value);
  final String value;

  static UserRole? tryParse(Object? raw) {
    if (raw is! String) return null;
    switch (raw.trim().toLowerCase()) {
      case 'admin':
        return UserRole.admin;
      case 'seller':
        return UserRole.seller;
      case 'customer':
        return UserRole.customer;
      default:
        return null;
    }
  }
}
