import '../../../core/api/api_client.dart';
import '../../../core/api/api_exception.dart';
import '../models/bill.dart';

class BillsApi {
  BillsApi(this.client);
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
        400 => 'Check the amount, date, payer and split. New selections must be active group participants.',
        404 => 'This bill or group is unavailable. It may have been deleted, or your access revoked.',
        409 =>
          'This change conflicts with the latest records. The bill may have changed, '
              'been deleted, or the group may have settlement history. Refresh before continuing.',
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

  T _decode<T>(T Function() decode, {bool write = false}) {
    try {
      return decode();
    } on FormatException {
      throw ApiException(
        'The backend returned invalid bill data.',
        outcomeUnknown: write,
      );
    }
  }

  Future<List<Bill>> list(String token, String groupId) async {
    final value = await _request('GET', '/groups/$groupId/bills', token);
    return _decode(() {
      if (value is! List) throw const FormatException('Invalid bill history.');
      return List.unmodifiable(value.map(Bill.fromJson));
    });
  }

  Future<Bill> detail(String token, String groupId, String billId) async {
    final value = await _request(
      'GET',
      '/groups/$groupId/bills/$billId',
      token,
    );
    return _decode(() => Bill.fromJson(value));
  }

  Future<Bill> create(
    String token,
    String groupId,
    BillInput input,
    String key,
  ) async {
    final value = await _request(
      'POST',
      '/groups/$groupId/bills',
      token,
      body: input.toJson(),
      key: key,
    );
    return _decode(() => Bill.fromJson(value), write: true);
  }

  Future<Bill> update(
    String token,
    String groupId,
    Bill bill,
    BillInput input,
  ) async {
    final value = await _request(
      'PUT',
      '/groups/$groupId/bills/${bill.id}',
      token,
      body: {...input.toJson(), 'expectedVersion': bill.version},
    );
    return _decode(() => Bill.fromJson(value), write: true);
  }

  Future<void> remove(String token, String groupId, Bill bill) async {
    await _request(
      'DELETE',
      '/groups/$groupId/bills/${bill.id}?expectedVersion=${bill.version}',
      token,
    );
  }
}
