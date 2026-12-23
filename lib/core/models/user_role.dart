enum UserRole {
  admin('admin'),
  seller('seller');

  const UserRole(this.value);
  final String value;

  static UserRole? tryParse(Object? raw) {
    if (raw is! String) return null;
    switch (raw.trim().toLowerCase()) {
      case 'admin':
        return UserRole.admin;
      case 'seller':
        return UserRole.seller;
      default:
        return null;
    }
  }
}
