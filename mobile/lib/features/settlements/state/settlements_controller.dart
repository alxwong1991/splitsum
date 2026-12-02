import 'package:flutter/foundation.dart';

import '../../../core/api/api_exception.dart';
import '../../auth/state/session_controller.dart';
import '../../groups/data/groups_api.dart';
import '../../groups/models/group.dart';
import '../data/settlements_api.dart';
import '../models/settlement.dart';

class SettlementsController extends ChangeNotifier {
  SettlementsController(this.session, this.groupId)
    : api = SettlementsApi(session.api.client),
      groupsApi = GroupsApi(session.api.client);

  final SessionController session;
  final String groupId;
  final SettlementsApi api;
  final GroupsApi groupsApi;
  GroupDetail? detail;
  List<DirectBalance>? balances;
  List<Settlement>? settlements;
  bool loading = false;
  String? error;
  bool _disposed = false;

  bool get canRecord =>
      !loading && error == null && detail?.group.isOwner == true;

  String personLabel(SettlementPerson person) {
    final matches = detail?.participants.where((p) => p.id == person.id);
    final participant = matches == null || matches.isEmpty
        ? null
        : matches.first;
    return '${person.name}'
        '${participant == null ? '' : ' (participant ${participant.position + 1})'}'
        '${person.id == detail?.group.selfParticipantId ? ' - you' : ''}'
        '${person.archived ? ' - archived' : ''}';
  }

  Future<void> load() async {
    if (loading) return;
    loading = true;
    error = null;
    if (!_disposed) notifyListeners();
    try {
      final group = await session.withSession(
        (token) => groupsApi.detail(token, groupId),
      );
      final debts = await session.withSession(
        (token) => api.balances(token, groupId),
      );
      final history = await session.withSession(
        (token) => api.list(token, groupId),
      );
      detail = group;
      balances = debts;
      settlements = history;
    } on ApiException catch (failure) {
      if (failure.status == 404) {
        detail = null;
        balances = null;
        settlements = null;
      }
      error = failure.message;
    } finally {
      loading = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
