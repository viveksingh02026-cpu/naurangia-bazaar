import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:naurangia_bazaar/core/models/firestore_helpers.dart';
import 'package:naurangia_bazaar/core/models/user_role.dart';

enum TicketStatus {
  open('open'),
  inProgress('in_progress'),
  resolved('resolved'),
  closed('closed');

  const TicketStatus(this.value);
  final String value;

  static TicketStatus fromString(Object? raw) {
    if (raw is String) {
      switch (raw.trim().toLowerCase()) {
        case 'open':
          return TicketStatus.open;
        case 'in_progress':
        case 'inprogress':
          return TicketStatus.inProgress;
        case 'resolved':
          return TicketStatus.resolved;
        case 'closed':
          return TicketStatus.closed;
      }
    }
    return TicketStatus.open;
  }
}

class TicketMessage {
  const TicketMessage({
    required this.senderUid,
    required this.senderRole,
    required this.senderName,
    required this.text,
    this.sentAt,
  });

  final String senderUid;
  final String senderRole;
  final String senderName;
  final String text;
  final DateTime? sentAt;

  factory TicketMessage.fromMap(Map<String, dynamic> map) {
    return TicketMessage(
      senderUid: (map['senderUid'] as String? ?? '').trim(),
      senderRole: (map['senderRole'] as String? ?? 'customer').trim(),
      senderName: (map['senderName'] as String? ?? '').trim(),
      text: (map['text'] as String? ?? '').trim(),
      sentAt: parseFirestoreDate(map['sentAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'senderUid': senderUid,
      'senderRole': senderRole,
      'senderName': senderName.trim(),
      'text': text.trim(),
      'sentAt': (sentAt ?? DateTime.now()).toIso8601String(),
    };
  }
}

class SupportTicket {
  const SupportTicket({
    required this.ticketId,
    required this.requesterUid,
    required this.requesterRole,
    required this.requesterName,
    required this.requesterPhone,
    this.shopId,
    required this.subject,
    required this.message,
    this.category = 'general',
    this.status = TicketStatus.open,
    this.adminReply = '',
    this.messages = const <TicketMessage>[],
    this.createdAt,
    this.updatedAt,
  });

  final String ticketId;
  final String requesterUid;
  final UserRole requesterRole;
  final String requesterName;
  final String requesterPhone;
  final String? shopId;
  final String subject;
  final String message;
  final String category;
  final TicketStatus status;
  final String adminReply;
  final List<TicketMessage> messages;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory SupportTicket.fromMap(
    Map<String, dynamic> map, {
    String? documentId,
  }) {
    final rawShopId = (map['shopId'] as String?)?.trim();
    final rawMessages = (map['messages'] as List<dynamic>? ?? const <dynamic>[])
        .whereType<Map<String, dynamic>>()
        .map(TicketMessage.fromMap)
        .toList();
    return SupportTicket(
      ticketId: (map['ticketId'] as String?)?.trim().isNotEmpty == true
          ? (map['ticketId'] as String).trim()
          : (documentId ?? ''),
      requesterUid: (map['requesterUid'] as String? ?? '').trim(),
      requesterRole:
          UserRole.tryParse(map['requesterRole']) ?? UserRole.customer,
      requesterName: (map['requesterName'] as String? ?? '').trim(),
      requesterPhone: (map['requesterPhone'] as String? ?? '').trim(),
      shopId: (rawShopId == null || rawShopId.isEmpty) ? null : rawShopId,
      subject: (map['subject'] as String? ?? '').trim(),
      message: (map['message'] as String? ?? '').trim(),
      category: (map['category'] as String? ?? 'general').trim(),
      status: TicketStatus.fromString(map['status']),
      adminReply: (map['adminReply'] as String? ?? '').trim(),
      messages: rawMessages,
      createdAt: parseFirestoreDate(map['createdAt']),
      updatedAt: parseFirestoreDate(map['updatedAt']),
    );
  }

  factory SupportTicket.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return SupportTicket.fromMap(
      doc.data() ?? const <String, dynamic>{},
      documentId: doc.id,
    );
  }

  Map<String, dynamic> toCreateFirestoreMap() {
    return <String, dynamic>{
      'ticketId': ticketId,
      'requesterUid': requesterUid,
      'requesterRole': requesterRole.value,
      'requesterName': requesterName.trim(),
      'requesterPhone': requesterPhone.trim(),
      'shopId': shopId,
      'subject': subject.trim(),
      'message': message.trim(),
      'category': category.trim(),
      'status': status.value,
      'adminReply': adminReply.trim(),
      'messages': messages.map((m) => m.toMap()).toList(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}
