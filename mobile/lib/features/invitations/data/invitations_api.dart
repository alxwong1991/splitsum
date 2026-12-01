import '../../../core/api/api_client.dart';
import '../../../core/api/api_exception.dart';
import '../models/invitation.dart';

class InvitationsApi {
  InvitationsApi(this.client);
  final ApiClient client;

  Future<Object?> _request(
    String method,
    String path,
    String token, {
    Map<String, Object?>? body,
  }) async {
    try {
      return await client.request(method, path, token: token, body: body);
    } on ApiException catch (failure) {
      if (failure.status == 404) {
        throw const ApiException(
          'Account, group or invitation not found, or access is unavailable.',
          status: 404,
        );
      }
      if (failure.status == 409) {
        throw const ApiException(
          'This invitation cannot be changed. It may already be answered, '
          'cancelled, or the account may already be a member. Refresh to check.',
          status: 409,
        );
      }
      rethrow;
    }
  }

  Future<List<Invitation>> _list(
    String token,
    String path, {
    bool owner = false,
  }) async {
    final value = await _request('GET', path, token);
    try {
      if (value is! List) throw const FormatException('Invalid invitations.');
      return List.unmodifiable(
        value.map((item) => Invitation.fromJson(item, owner: owner)),
      );
    } on FormatException {
      throw const ApiException('The backend returned invalid invitation data.');
    }
  }

  Future<List<Invitation>> received(String token) =>
      _list(token, '/invitations');

  Future<List<Invitation>> sent(String token, String groupId) =>
      _list(token, '/groups/$groupId/invitations', owner: true);

  Future<void> send(String token, String groupId, String email) async {
    await _request(
      'POST',
      '/groups/$groupId/invitations',
      token,
      body: {'email': email},
    );
  }

  Future<void> cancel(String token, String groupId, String invitationId) async {
    await _request(
      'PATCH',
      '/groups/$groupId/invitations/$invitationId/cancel',
      token,
    );
  }

  Future<void> accept(String token, String invitationId, String name) async {
    await _request(
      'POST',
      '/invitations/$invitationId/accept',
      token,
      body: {'name': name},
    );
  }

  Future<void> decline(String token, String invitationId) async {
    await _request('POST', '/invitations/$invitationId/decline', token);
  }
}
