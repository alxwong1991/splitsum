import 'package:flutter/foundation.dart';

import '../../../core/api/api_exception.dart';
import '../../auth/state/session_controller.dart';
import '../data/invitations_api.dart';
import '../models/invitation.dart';

class GroupInvitationsController extends ChangeNotifier {
  GroupInvitationsController(this.session, this.groupId)
    : api = InvitationsApi(session.api.client);

  final SessionController session;
  final String groupId;
  final InvitationsApi api;
  List<Invitation>? invitations;
  bool loading = false;
  bool busy = false;
  bool needsRefresh = false;
  String? error;
  bool _disposed = false;

  bool get canChange =>
      !loading &&
      !busy &&
      !needsRefresh &&
      invitations != null &&
      error == null;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() async {
    if (loading || busy) return;
    loading = true;
    error = null;
    _notify();
    try {
      invitations = await session.withSession(
        (token) => api.sent(token, groupId),
      );
      needsRefresh = false;
    } on ApiException catch (failure) {
      if (failure.status == 404) invitations = null;
      error = failure.message;
    } finally {
      loading = false;
      _notify();
    }
  }

  Future<bool> send(String email) =>
      _change((token) => api.send(token, groupId, email));

  Future<bool> cancel(String invitationId) =>
      _change((token) => api.cancel(token, groupId, invitationId));

  Future<bool> _change(Future<void> Function(String) action) async {
    if (!canChange) return false;
    busy = true;
    error = null;
    _notify();
    try {
      await session.withSession(action);
      try {
        invitations = await session.withSession(
          (token) => api.sent(token, groupId),
        );
      } on ApiException catch (failure) {
        needsRefresh = true;
        error =
            'Saved, but the latest invitations could not be loaded. '
            'Refresh before another change. ${failure.message}';
      }
      return true;
    } on ApiException catch (failure) {
      needsRefresh = failure.outcomeUnknown || failure.status == 409;
      error = failure.outcomeUnknown
          ? '${failure.message} The change may have completed. Wait and refresh before retrying.'
          : failure.message;
      return false;
    } finally {
      busy = false;
      _notify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
