import 'package:flutter/foundation.dart';

import '../../../core/api/api_exception.dart';
import '../../auth/state/session_controller.dart';
import '../../groups/data/groups_api.dart';
import '../../groups/models/group.dart';
import '../data/bills_api.dart';
import '../models/bill.dart';

class BillsController extends ChangeNotifier {
  BillsController(this.session, this.groupId)
    : api = BillsApi(session.api.client),
      groupsApi = GroupsApi(session.api.client);

  final SessionController session;
  final String groupId;
  final BillsApi api;
  final GroupsApi groupsApi;
  GroupDetail? groupDetail;
  List<Bill>? bills;
  Bill? bill;
  bool loading = false;
  bool busy = false;
  bool needsRefresh = false;
  String? error;
  bool _disposed = false;

  bool get canCreate =>
      !loading &&
      !busy &&
      !needsRefresh &&
      error == null &&
      groupDetail != null;
  bool get canEdit =>
      canCreate &&
      groupDetail!.group.isOwner &&
      !needsRefresh &&
      bill != null &&
      !groupDetail!.group.hasEverHadSettlement;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load({String? billId}) async {
    if (loading || busy) return;
    loading = true;
    error = null;
    bill = null;
    _notify();
    try {
      final group = await session.withSession(
        (token) => groupsApi.detail(token, groupId),
      );
      if (billId == null) {
        bills = await session.withSession((token) => api.list(token, groupId));
      } else {
        bill = await session.withSession(
          (token) => api.detail(token, groupId, billId),
        );
      }
      groupDetail = group;
      needsRefresh = false;
    } on ApiException catch (failure) {
      if (failure.status == 404) {
        groupDetail = null;
        bills = null;
      }
      error = failure.message;
    } finally {
      loading = false;
      _notify();
    }
  }

  Future<bool> remove() async {
    if (!canEdit) return false;
    final current = bill!;
    busy = true;
    error = null;
    _notify();
    try {
      await session.withSession((token) => api.remove(token, groupId, current));
      bill = null;
      return true;
    } on ApiException catch (failure) {
      needsRefresh = true;
      error = failure.outcomeUnknown
          ? '${failure.message} Deletion may have completed. Refresh to check before another change.'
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
