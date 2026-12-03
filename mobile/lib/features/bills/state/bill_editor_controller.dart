import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../../core/api/api_exception.dart';
import '../../auth/state/session_controller.dart';
import '../data/bills_api.dart';
import '../models/bill.dart';

class BillEditorController extends ChangeNotifier {
  BillEditorController(this.session, this.groupId, this.original)
    : api = BillsApi(session.api.client);

  final SessionController session;
  final String groupId;
  final Bill? original;
  final BillsApi api;
  bool busy = false;
  bool needsReload = false;
  bool completed = false;
  String? error;
  BillInput? _pending;
  String? _key;
  bool _disposed = false;

  bool get awaitingRetry => _pending != null;

  Future<Bill?> save(BillInput input) async {
    if (busy || needsReload || completed) return null;
    // After an uncertain create, retry the original payload and key even if a
    // later retry fails definitively: the first request may already have saved.
    final request = _pending ?? input;
    if (original == null && _pending == null) {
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
        (token) => original == null
            ? api.create(token, groupId, request, _key!)
            : api.update(token, groupId, original!, request),
      );
      _pending = null;
      completed = true;
      return result;
    } on ApiException catch (failure) {
      if (original == null && (failure.outcomeUnknown || _pending != null)) {
        _pending = request;
        error =
            '${failure.message} The bill may have saved. Retry the same save below; '
            'the same request key prevents a duplicate. If leaving, check history before re-entering it.';
      } else {
        _pending = null;
        // Edits use version checks, not create's idempotency key; reload on
        // uncertain or stale results rather than issuing another blind edit.
        needsReload =
            failure.outcomeUnknown ||
            failure.status == 404 ||
            failure.status == 409;
        error = failure.outcomeUnknown
            ? '${failure.message} The edit may have completed. Reload and review the latest bill before saving again.'
            : failure.message;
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
