enum InvitationStatus {
  pending('PENDING', 'Pending'),
  accepted('ACCEPTED', 'Accepted'),
  declined('DECLINED', 'Declined'),
  cancelled('CANCELLED', 'Cancelled');

  const InvitationStatus(this.value, this.label);
  final String value;
  final String label;

  static InvitationStatus parse(Object? value) => values.firstWhere(
    (status) => status.value == value,
    orElse: () => throw const FormatException('Invalid invitation status.'),
  );
}

class Invitation {
  const Invitation({
    required this.id,
    required this.groupId,
    required this.groupName,
    required this.status,
    required this.createdAt,
    this.recipientEmail,
  });

  final String id;
  final String groupId;
  final String groupName;
  final InvitationStatus status;
  final DateTime createdAt;
  final String? recipientEmail;

  factory Invitation.fromJson(Object? value, {bool owner = false}) {
    if (value is! Map<String, dynamic> ||
        value['id'] is! String ||
        (value['id'] as String).isEmpty ||
        value['groupId'] is! String ||
        (value['groupId'] as String).isEmpty ||
        value['groupName'] is! String ||
        value['createdAt'] is! String ||
        (owner && value['recipientEmail'] is! String)) {
      throw const FormatException('Invalid invitation.');
    }
    final date = DateTime.tryParse(value['createdAt'] as String);
    if (date == null) throw const FormatException('Invalid invitation date.');
    return Invitation(
      id: value['id'] as String,
      groupId: value['groupId'] as String,
      groupName: value['groupName'] as String,
      status: InvitationStatus.parse(value['status']),
      createdAt: date,
      recipientEmail: owner ? value['recipientEmail'] as String : null,
    );
  }
}
