class GroupSummary {
  const GroupSummary({
    required this.groupId,
    required this.generatedAt,
    required this.text,
  });

  final String groupId;
  final DateTime generatedAt;
  final String text;

  factory GroupSummary.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['groupId'] is! String ||
        (value['groupId'] as String).isEmpty ||
        value['currency'] != 'HKD' ||
        value['generatedAt'] is! String ||
        value['text'] is! String ||
        (value['text'] as String).trim().isEmpty) {
      throw const FormatException('Invalid group summary.');
    }
    final generatedAt = DateTime.tryParse(value['generatedAt'] as String);
    if (generatedAt == null || !generatedAt.isUtc) {
      throw const FormatException('Invalid summary timestamp.');
    }
    return GroupSummary(
      groupId: value['groupId'] as String,
      generatedAt: generatedAt,
      text: value['text'] as String,
    );
  }
}
