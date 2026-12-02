import 'package:flutter/foundation.dart';

import '../../../core/api/api_exception.dart';
import '../../auth/state/session_controller.dart';
import '../../invitations/data/invitations_api.dart';
import '../../invitations/models/invitation.dart';
import '../data/notifications_api.dart';
import '../models/app_notification.dart';

class NotificationsController extends ChangeNotifier {
  NotificationsController(this.session)
    : api = NotificationsApi(session.api.client),
      invitationsApi = InvitationsApi(session.api.client);

  final SessionController session;
  final NotificationsApi api;
  final InvitationsApi invitationsApi;
  List<AppNotification>? items;
  List<Invitation> pending = [];
  int? unreadCount;
  String? nextCursor;
  String? error;
  bool loading = false;
  bool busy = false;
  bool needsRefresh = false;
  bool _disposed = false;

  bool get canChange =>
      !loading && !busy && !needsRefresh && items != null && error == null;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> _refresh() async {
    late NotificationPage page;
    late int count;
    late List<Invitation> invitations;
    await Future.wait<void>([
      session.withSession((token) => api.list(token)).then((value) {
        page = value;
      }),
      session.withSession(api.unreadCount).then((value) {
        count = value;
      }),
      session.withSession(invitationsApi.received).then((value) {
        invitations = value;
      }),
    ]);
    items = page.items;
    nextCursor = page.nextCursor;
    unreadCount = count;
    pending = invitations;
    needsRefresh = false;
  }

  Future<void> load() async {
    if (loading || busy) return;
    loading = true;
    error = null;
    _notify();
    try {
      await _refresh();
    } on ApiException catch (failure) {
      error = failure.message;
    } finally {
      loading = false;
      _notify();
    }
  }

  Future<void> loadMore() async {
    final cursor = nextCursor;
    if (!canChange || cursor == null) return;
    loading = true;
    error = null;
    _notify();
    try {
      final page = await session.withSession(
        (token) => api.list(token, before: cursor),
      );
      final existing = items!.map((item) => item.id).toSet();
      items = [
        ...items!,
        ...page.items.where((item) => !existing.contains(item.id)),
      ];
      nextCursor = page.nextCursor;
    } on ApiException catch (failure) {
      error = failure.message;
    } finally {
      loading = false;
      _notify();
    }
  }

  Future<bool> accept(String id, String name) =>
      _change((token) => invitationsApi.accept(token, id, name));

  Future<bool> decline(String id) =>
      _change((token) => invitationsApi.decline(token, id));

  Future<bool> markRead(String id) =>
      _change((token) => api.markRead(token, id));

  Future<bool> remove(String id) => _change((token) => api.remove(token, id));

  Future<bool> _change(Future<void> Function(String) action) async {
    if (!canChange) return false;
    busy = true;
    error = null;
    _notify();
    try {
      await session.withSession(action);
      try {
        await _refresh();
      } on ApiException catch (failure) {
        needsRefresh = true;
        error =
            'Saved, but the inbox could not be refreshed. ${failure.message}';
      }
      return true;
    } on ApiException catch (failure) {
      needsRefresh =
          failure.outcomeUnknown ||
          failure.status == 409 ||
          failure.status == 404;
      error = failure.outcomeUnknown
          ? '${failure.message} The action may have completed. Wait and refresh before retrying.'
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
