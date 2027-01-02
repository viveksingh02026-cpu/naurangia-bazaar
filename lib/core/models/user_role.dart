enum UserRole {
  superAdmin('super_admin'),
  subAdmin('sub_admin'),
  areaManager('area_manager'),
  admin('admin'),
  seller('seller'),
  deliveryBoy('delivery_boy'),
  customer('customer');

  const UserRole(this.value);
  final String value;

  bool get isSuperAdmin => this == UserRole.superAdmin;

  bool get isSubAdmin => this == UserRole.subAdmin || this == UserRole.admin;

  bool get isAreaManager => this == UserRole.areaManager;

  bool get isDeliveryBoy => this == UserRole.deliveryBoy;

  bool get isAdminLevel =>
      this == UserRole.superAdmin ||
      this == UserRole.subAdmin ||
      this == UserRole.areaManager ||
      this == UserRole.admin;

  static UserRole? tryParse(Object? raw) {
    if (raw is! String) return null;
    switch (raw.trim().toLowerCase()) {
      case 'super_admin':
      case 'superadmin':
        return UserRole.superAdmin;
      case 'sub_admin':
      case 'subadmin':
        return UserRole.subAdmin;
      case 'area_manager':
      case 'areamanager':
        return UserRole.areaManager;
      case 'admin':
        return UserRole.admin;
      case 'seller':
        return UserRole.seller;
      case 'delivery_boy':
      case 'deliveryboy':
        return UserRole.deliveryBoy;
      case 'customer':
        return UserRole.customer;
      default:
        return null;
    }
  }
}
