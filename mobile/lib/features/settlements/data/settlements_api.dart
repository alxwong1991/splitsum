import '../../../core/api/api_client.dart';
import '../../../core/api/api_exception.dart';
import '../models/settlement.dart';

class SettlementsApi {
  SettlementsApi(this.client);
  final ApiClient client;

  Future<Object?> _request(
    String method,
    String path,
    String token, {
    Map<String, Object?>? body,
    String? key,
  }) async {
    try {
      return await client.request(
        method,
        path,
        token: token,
        body: body,
        idempotencyKey: key,
      );
    } on ApiException catch (failure) {
      final message = switch (failure.status) {
        400 => 'The settlement was rejected. Check the latest direct debt, participants and amount; overpayments are not allowed.',
        404 => 'This group is unavailable or your access has changed.',
        409 => 'This save conflicts with an existing request. Reload balances and check settlement history before recording again.',
        _ => null,
      };
      if (message == null) rethrow;
      throw ApiException(
        message,
        status: failure.status,
        outcomeUnknown: failure.outcomeUnknown,
      );
    }
  }

  Future<List<DirectBalance>> balances(String token, String groupId) async {
    final value = await _request('GET', '/groups/$groupId/balances', token);
    try {
      if (value is! List) throw const FormatException('Invalid balances.');
      return List.unmodifiable(value.map(DirectBalance.fromJson));
    } on FormatException {
      throw const ApiException('The backend returned invalid balance data.');
    }
  }

  Future<List<Settlement>> list(String token, String groupId) async {
    final value = await _request('GET', '/groups/$groupId/settlements', token);
    try {
      if (value is! List) throw const FormatException('Invalid settlements.');
      final settlements = value.map(Settlement.fromJson).toList();
      if (settlements.any((item) => item.groupId != groupId)) {
        throw const FormatException('Invalid settlement group.');
      }
      return List.unmodifiable(settlements);
    } on FormatException {
      throw const ApiException('The backend returned invalid settlement data.');
    }
  }

  Future<Settlement> create(
    String token,
    String groupId,
    DirectBalance debt,
    int amountCents,
    String key,
  ) async {
    final value = await _request(
      'POST',
      '/groups/$groupId/settlements',
      token,
      key: key,
      body: {
        'fromParticipantId': debt.from.id,
        'toParticipantId': debt.to.id,
        'amountCents': amountCents,
      },
    );
    try {
      final settlement = Settlement.fromJson(value);
      if (settlement.groupId != groupId ||
          settlement.from.id != debt.from.id ||
          settlement.to.id != debt.to.id ||
          settlement.amountCents != amountCents) {
        throw const FormatException('Invalid saved settlement.');
      }
      return settlement;
    } on FormatException {
      throw const ApiException(
        'The backend returned invalid settlement data. The payment may have been recorded.',
        outcomeUnknown: true,
      );
    }
  }
}
