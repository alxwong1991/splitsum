import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../../core/api/api_exception.dart';
import '../../auth/state/session_controller.dart';
import '../data/settlements_api.dart';
import '../models/settlement.dart';

class SettlementEditorController extends ChangeNotifier {
  SettlementEditorController(this.session, this.groupId, this.debt)
    : api = SettlementsApi(session.api.client);

  final SessionController session;
  final String groupId;
  final DirectBalance debt;
  final SettlementsApi api;
  bool busy = false;
  bool completed = false;
  bool needsReload = false;
  String? error;
  int? _pendingAmount;
  String? _key;
  bool _disposed = false;

  bool get awaitingRetry => _pendingAmount != null;

  Future<Settlement?> save(int amountCents) async {
    if (busy || completed || needsReload) return null;
    // Keep the original amount and key after an uncertain response so a retry
    // cannot record a second payment. This state lasts only while the form is open.
    final amount = _pendingAmount ?? amountCents;
    if (_pendingAmount == null) {
      final random = Random.secure();
      _key = List.generate(
        16,
        (_) => random.nextInt(256),
      ).map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
    }
    busy = true;
    error = null;
    if (!_disposed) notifyListeners();
    try {
      final result = await session.withSession(
        (token) => api.create(token, groupId, debt, amount, _key!),
      );
      _pendingAmount = null;
      completed = true;
      return result;
    } on ApiException catch (failure) {
      if (failure.outcomeUnknown || _pendingAmount != null) {
        _pendingAmount = amount;
        error =
            '${failure.message} Retry the same save below. The same request '
            'key prevents duplicates. If leaving, check history before re-entering.';
      } else {
        _pendingAmount = null;
        needsReload = [400, 404, 409].contains(failure.status);
        error = failure.message;
      }
      return null;
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
