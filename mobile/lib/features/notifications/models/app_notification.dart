import '../../invitations/models/invitation.dart';

enum NotificationType {
  received('INVITATION_RECEIVED', 'You are invited'),
  accepted('INVITATION_ACCEPTED', 'Invitation accepted'),
  declined('INVITATION_DECLINED', 'Invitation declined'),
  billCreated('BILL_CREATED', 'New group bill');

  const NotificationType(this.value, this.label);
  final String value;
  final String label;
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.createdAt,
    required this.readAt,
    required this.invitationId,
    required this.groupName,
    required this.invitationStatus,
    required this.inviteeEmail,
    required this.groupId,
    required this.billId,
    required this.actorName,
  });

  final String id;
  final NotificationType type;
  final DateTime createdAt;
  final DateTime? readAt;
  final String? invitationId;
  final String groupId;
  final String? billId;
  final String? actorName;
  final String groupName;
  final InvitationStatus? invitationStatus;
  final String? inviteeEmail;

  factory AppNotification.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['id'] is! String ||
        value['groupId'] is! String ||
        value['groupName'] is! String ||
        value['createdAt'] is! String ||
        !value.containsKey('readAt') ||
        !(value['readAt'] == null || value['readAt'] is String) ||
        !value.containsKey('inviteeEmail') ||
        !(value['inviteeEmail'] == null || value['inviteeEmail'] is String)) {
      throw const FormatException('Invalid notification.');
    }
    final type = NotificationType.values.firstWhere(
      (type) => type.value == value['type'],
      orElse: () => throw const FormatException('Invalid notification type.'),
    );
    final isBill = type == NotificationType.billCreated;
    if (isBill) {
      if (value['billId'] is! String ||
          value['actorName'] is! String ||
          (value['actorName'] as String).isEmpty ||
          value['invitationId'] != null ||
          value['invitationStatus'] != null) {
        throw const FormatException('Invalid bill notification.');
      }
    } else if (value['invitationId'] is! String) {
      throw const FormatException('Missing invitation.');
    }
    if ((type == NotificationType.accepted ||
            type == NotificationType.declined) &&
        value['inviteeEmail'] == null) {
      throw const FormatException('Missing invited account.');
    }
    final date = DateTime.tryParse(value['createdAt'] as String);
    final readAt = value['readAt'] == null
        ? null
        : DateTime.tryParse(value['readAt'] as String);
    if (date == null || (value['readAt'] != null && readAt == null)) {
      throw const FormatException('Invalid notification date.');
    }
    return AppNotification(
      id: value['id'] as String,
      type: type,
      createdAt: date,
      readAt: readAt,
      invitationId: value['invitationId'] as String?,
      groupId: value['groupId'] as String,
      billId: isBill ? value['billId'] as String : null,
      actorName: isBill ? value['actorName'] as String : null,
      groupName: value['groupName'] as String,
      invitationStatus: isBill
          ? null
          : InvitationStatus.parse(value['invitationStatus']),
      inviteeEmail: value['inviteeEmail'] as String?,
    );
  }
}

class NotificationPage {
  const NotificationPage(this.items, this.nextCursor);
  final List<AppNotification> items;
  final String? nextCursor;

  factory NotificationPage.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['items'] is! List ||
        !value.containsKey('nextCursor') ||
        !(value['nextCursor'] == null || value['nextCursor'] is String)) {
      throw const FormatException('Invalid notification page.');
    }
    return NotificationPage(
      List.unmodifiable((value['items'] as List).map(AppNotification.fromJson)),
      value['nextCursor'] as String?,
    );
  }
}
