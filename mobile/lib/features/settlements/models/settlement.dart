class SettlementPerson {
  const SettlementPerson(this.id, this.name, this.archived);
  final String id;
  final String name;
  final bool archived;

  factory SettlementPerson.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['id'] is! String ||
        (value['id'] as String).isEmpty ||
        value['name'] is! String ||
        value['archived'] is! bool) {
      throw const FormatException('Invalid settlement participant.');
    }
    return SettlementPerson(
      value['id'] as String,
      value['name'] as String,
      value['archived'] as bool,
    );
  }
}

class DirectBalance {
  const DirectBalance(this.from, this.to, this.amountCents);
  final SettlementPerson from;
  final SettlementPerson to;
  final int amountCents;

  factory DirectBalance.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['amountCents'] is! int ||
        (value['amountCents'] as int) < 1 ||
        (value['amountCents'] as int) > 9007199254740991) {
      throw const FormatException('Invalid direct balance.');
    }
    final from = SettlementPerson.fromJson(value['fromParticipant']);
    final to = SettlementPerson.fromJson(value['toParticipant']);
    if (from.id == to.id) {
      throw const FormatException('Invalid direct balance participants.');
    }
    return DirectBalance(from, to, value['amountCents'] as int);
  }
}

class Settlement {
  const Settlement({
    required this.id,
    required this.groupId,
    required this.from,
    required this.to,
    required this.amountCents,
    required this.createdAt,
  });

  final String id;
  final String groupId;
  final SettlementPerson from;
  final SettlementPerson to;
  final int amountCents;
  final DateTime createdAt;

  factory Settlement.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['id'] is! String ||
        (value['id'] as String).isEmpty ||
        value['groupId'] is! String ||
        value['amountCents'] is! int ||
        (value['amountCents'] as int) < 1 ||
        (value['amountCents'] as int) > 2147483647 ||
        value['createdAt'] is! String) {
      throw const FormatException('Invalid settlement.');
    }
    final createdAt = DateTime.tryParse(value['createdAt'] as String);
    final from = SettlementPerson.fromJson(value['fromParticipant']);
    final to = SettlementPerson.fromJson(value['toParticipant']);
    if (createdAt == null || from.id == to.id) {
      throw const FormatException('Invalid settlement details.');
    }
    return Settlement(
      id: value['id'] as String,
      groupId: value['groupId'] as String,
      from: from,
      to: to,
      amountCents: value['amountCents'] as int,
      createdAt: createdAt,
    );
  }
}
