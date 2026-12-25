enum VerificationStatus {
  approved('approved'),
  pending('pending'),
  rejected('rejected'),
  suspended('suspended');

  const VerificationStatus(this.value);
  final String value;

  static VerificationStatus? tryParse(Object? raw) {
    if (raw is! String) return null;
    switch (raw.trim().toLowerCase()) {
      case 'approved':
        return VerificationStatus.approved;
      case 'pending':
        return VerificationStatus.pending;
      case 'rejected':
        return VerificationStatus.rejected;
      case 'suspended':
        return VerificationStatus.suspended;
      default:
        return null;
    }
  }
}

enum ProductApprovalStatus {
  approved('approved'),
  pending('pending'),
  rejected('rejected'),
  changesRequested('changes_requested');

  const ProductApprovalStatus(this.value);
  final String value;

  static ProductApprovalStatus? tryParse(Object? raw) {
    if (raw is! String) return null;
    switch (raw.trim().toLowerCase()) {
      case 'approved':
        return ProductApprovalStatus.approved;
      case 'pending':
        return ProductApprovalStatus.pending;
      case 'rejected':
        return ProductApprovalStatus.rejected;
      case 'changes_requested':
      case 'changesrequested':
        return ProductApprovalStatus.changesRequested;
      default:
        return null;
    }
  }
}
