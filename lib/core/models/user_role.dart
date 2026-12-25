enum UserRole {
  superAdmin('super_admin'),
  admin('admin'),
  seller('seller'),
  customer('customer');

  const UserRole(this.value);
  final String value;

  bool get isAdminLevel =>
      this == UserRole.admin || this == UserRole.superAdmin;

  static UserRole? tryParse(Object? raw) {
    if (raw is! String) return null;
    switch (raw.trim().toLowerCase()) {
      case 'super_admin':
      case 'superadmin':
        return UserRole.superAdmin;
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
