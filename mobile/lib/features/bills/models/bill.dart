class BillPerson {
  const BillPerson(this.id, this.name, this.archived);
  final String id;
  final String name;
  final bool archived;

  factory BillPerson.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['id'] is! String ||
        (value['id'] as String).isEmpty ||
        value['name'] is! String ||
        value['archived'] is! bool) {
      throw const FormatException('Invalid bill participant.');
    }
    return BillPerson(
      value['id'] as String,
      value['name'] as String,
      value['archived'] as bool,
    );
  }
}

class BillShare {
  const BillShare(this.participant, this.amountCents);
  final BillPerson participant;
  final int amountCents;

  factory BillShare.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['amountCents'] is! int ||
        (value['amountCents'] as int) < 0) {
      throw const FormatException('Invalid bill share.');
    }
    return BillShare(
      BillPerson.fromJson(value['participant']),
      value['amountCents'] as int,
    );
  }
}

class Bill {
  const Bill({
    required this.id,
    required this.groupId,
    required this.description,
    required this.billDate,
    required this.totalCents,
    required this.version,
    required this.payer,
    required this.shares,
  });

  final String id;
  final String groupId;
  final String description;
  final DateTime billDate;
  final int totalCents;
  final int version;
  final BillPerson payer;
  final List<BillShare> shares;

  factory Bill.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['id'] is! String ||
        (value['id'] as String).isEmpty ||
        value['groupId'] is! String ||
        value['description'] is! String ||
        value['billDate'] is! String ||
        value['currency'] != 'HKD' ||
        value['totalCents'] is! int ||
        (value['totalCents'] as int) < 1 ||
        (value['totalCents'] as int) > 2147483647 ||
        value['version'] is! int ||
        (value['version'] as int) < 1 ||
        value['shares'] is! List) {
      throw const FormatException('Invalid bill.');
    }
    final dateText = value['billDate'] as String;
    final date = DateTime.tryParse(dateText);
    if (date == null || formatBillDate(date) != dateText) {
      throw const FormatException('Invalid bill date.');
    }
    final shares = (value['shares'] as List).map(BillShare.fromJson).toList();
    if (shares.isEmpty ||
        shares.fold<int>(0, (total, share) => total + share.amountCents) !=
            value['totalCents'] ||
        shares.map((share) => share.participant.id).toSet().length !=
            shares.length) {
      throw const FormatException('Invalid saved bill shares.');
    }
    return Bill(
      id: value['id'] as String,
      groupId: value['groupId'] as String,
      description: value['description'] as String,
      billDate: date,
      totalCents: value['totalCents'] as int,
      version: value['version'] as int,
      payer: BillPerson.fromJson(value['payer']),
      shares: List.unmodifiable(shares),
    );
  }
}

class BillInput {
  BillInput({
    required this.description,
    required this.date,
    required this.totalCents,
    required this.payerId,
    required Iterable<String> participantIds,
  }) : participantIds = List.unmodifiable(participantIds.toList()..sort());

  final String description;
  final DateTime date;
  final int totalCents;
  final String payerId;
  final List<String> participantIds;

  Map<String, Object?> toJson() => {
    'description': description,
    'billDate': formatBillDate(date),
    'totalCents': totalCents,
    'payerId': payerId,
    'participantIds': participantIds,
  };
}

String formatBillDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

String formatCents(int cents) =>
    '${cents ~/ 100}.${(cents % 100).toString().padLeft(2, '0')}';

int? parseHkdCents(String input) {
  final value = input.trim();
  if (!RegExp(r'^\d{1,8}(\.\d{1,2})?$').hasMatch(value)) return null;
  final parts = value.split('.');
  final cents =
      int.parse(parts.first) * 100 +
      int.parse(parts.length == 2 ? parts[1].padRight(2, '0') : '0');
  return cents >= 1 && cents <= 2147483647 ? cents : null;
}
