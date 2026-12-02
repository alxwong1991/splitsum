import 'package:flutter/foundation.dart';

import '../../../core/api/api_exception.dart';
import '../../auth/state/session_controller.dart';
import '../data/summaries_api.dart';
import '../models/group_summary.dart';

class SummaryController extends ChangeNotifier {
  SummaryController(this.session, this.groupId)
    : api = SummariesApi(session.api.client);

  final SessionController session;
  final String groupId;
  final SummariesApi api;
  GroupSummary? summary;
  bool loading = false;
  String? error;
  bool _disposed = false;

  bool get canShare => !loading && error == null && summary != null;

  Future<void> load() async {
    if (loading) return;
    loading = true;
    summary = null;
    error = null;
    if (!_disposed) notifyListeners();
    try {
      summary = await session.withSession((token) => api.group(token, groupId));
    } on ApiException catch (failure) {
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
