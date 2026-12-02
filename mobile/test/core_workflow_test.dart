import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mobile/core/auth/token_store.dart';
import 'package:mobile/features/auth/state/session_controller.dart';
import 'package:mobile/features/auth/state/session_scope.dart';
import 'package:mobile/features/bills/models/bill.dart';
import 'package:mobile/features/bills/state/bill_editor_controller.dart';
import 'package:mobile/features/groups/screens/group_screen.dart';
import 'package:mobile/features/settlements/models/settlement.dart';
import 'package:mobile/features/settlements/state/settlement_editor_controller.dart';

import 'auth_test_helpers.dart';

const _groupId = 'core-group';
const _payer = {'id': 'payer', 'name': 'Demo A', 'archived': false};
const _debtor = {'id': 'debtor', 'name': 'Demo B', 'archived': false};
final _group = {
  'id': _groupId,
  'name': 'Core Dinner',
  'selfParticipantId': 'payer',
  'createdAt': '2026-12-02T00:00:00Z',
  'role': 'owner',
  'hasEverHadSettlement': false,
  'participants': [
    {
      ..._payer,
      'position': 0,
      'linkedAccount': false,
      'createdAt': '2026-12-02T00:00:00Z',
    },
    {
      ..._debtor,
      'position': 1,
      'linkedAccount': true,
      'createdAt': '2026-12-02T00:00:00Z',
    },
  ],
};
final _bill = {
  'id': 'saved-bill',
  'groupId': _groupId,
  'description': 'Dinner',
  'billDate': '2026-12-02',
  'currency': 'HKD',
  'totalCents': 101,
  'version': 1,
  'payer': _payer,
  'shares': [
    {'participant': _debtor, 'amountCents': 101},
  ],
};
final _settlement = {
  'id': 'saved-settlement',
  'groupId': _groupId,
  'fromParticipant': _debtor,
  'toParticipant': _payer,
  'amountCents': 51,
  'createdAt': '2026-12-02T00:00:00Z',
};

BillInput _input(int cents) => BillInput(
  description: 'Dinner',
  date: DateTime(2026, 12, 2),
  totalCents: cents,
  payerId: 'payer',
  participantIds: ['debtor'],
);

Future<SessionController> _session(
  Future<http.Response> Function(http.Request) handler,
) async {
  final session = testSession(
    store: MemoryTokenStore()
      ..value = StoredSession(
        'synthetic-token',
        DateTime.now().add(const Duration(minutes: 30)),
      ),
    handler: (request) => request.url.path == '/users/me'
        ? Future.value(http.Response(accountJson, 200))
        : handler(request),
  );
  addTearDown(() {
    session.dispose();
    session.api.close();
  });
  await session.restore();
  return session;
}

void main() {
  test('HKD input converts exactly to cents and rejects invalid amounts', () {
    for (final entry in {
      '0.01': 1,
      '1.01': 101,
      '21.10': 2110,
      '21474836.47': 2147483647,
    }.entries) {
      expect(parseHkdCents(entry.key), entry.value);
      expect(formatCents(entry.value), entry.key);
    }
    for (final invalid in [
      '',
      '0',
      '-1',
      '1.001',
      '1e2',
      'NaN',
      '21474836.48',
    ]) {
      expect(parseHkdCents(invalid), isNull, reason: invalid);
    }
  });

  test('bill save keeps its key/payload through an uncertain result and a failed retry', () async {
    final requests = <http.Request>[];
    final firstResponse = Completer<http.Response>();
    final session = await _session((request) async {
      requests.add(request);
      return switch (requests.length) {
        1 => firstResponse.future,
        2 => http.Response('{}', 429),
        _ => http.Response(jsonEncode(_bill), 201),
      };
    });
    final editor = BillEditorController(session, _groupId, null);
    addTearDown(editor.dispose);
    final firstSave = editor.save(_input(101));
    expect(await editor.save(_input(999)), isNull);
    firstResponse.complete(http.Response('{}', 500));
    expect(await firstSave, isNull);
    expect(editor.awaitingRetry, isTrue);
    expect(await editor.save(_input(999)), isNull);
    expect(editor.awaitingRetry, isTrue);
    expect((await editor.save(_input(999)))?.totalCents, 101);
    expect(requests, hasLength(3));
    expect(
      requests.map((request) => request.headers['Idempotency-Key']).toSet(),
      hasLength(1),
    );
    expect(requests.first.headers['Idempotency-Key'], isNotEmpty);
    expect(requests.map((request) => request.body).toSet(), hasLength(1));
    expect(await editor.save(_input(101)), isNull);
    expect(requests, hasLength(3));
  });

  test('settlement retry preserves the original payment and prevents duplicate submissions', () async {
    final requests = <http.Request>[];
    final firstResponse = Completer<http.Response>();
    final session = await _session((request) async {
      requests.add(request);
      return switch (requests.length) {
        1 => firstResponse.future,
        2 => http.Response('{}', 429),
        _ => http.Response(jsonEncode(_settlement), 201),
      };
    });
    final editor = SettlementEditorController(
      session,
      _groupId,
      DirectBalance.fromJson({
        'fromParticipant': _debtor,
        'toParticipant': _payer,
        'amountCents': 101,
      }),
    );
    addTearDown(editor.dispose);
    final firstSave = editor.save(51);
    expect(await editor.save(99), isNull);
    firstResponse.complete(http.Response('{}', 500));
    expect(await firstSave, isNull);
    expect(await editor.save(99), isNull);
    expect(editor.awaitingRetry, isTrue);
    expect((await editor.save(99))?.amountCents, 51);
    expect(
      requests.map((request) => request.headers['Idempotency-Key']).toSet(),
      hasLength(1),
    );
    expect(requests.first.headers['Idempotency-Key'], isNotEmpty);
    expect(requests.map((request) => request.body).toSet(), hasLength(1));
    expect(await editor.save(51), isNull);
    expect(requests, hasLength(3));
  });

  testWidgets(
    'group error recovery -> validated bill form -> saved backend shares -> summary preview',
    (tester) async {
      var groupReads = 0;
      Map<String, dynamic>? saved;
      const summaryText =
          'SplitSum - Core Dinner\nDemo B owes Demo A: HKD 1.01';
      final session = await _session((request) async {
        switch ('${request.method} ${request.url.path}') {
          case 'GET /groups/$_groupId':
            groupReads++;
            return groupReads == 1
                ? http.Response('{}', 503)
                : http.Response(jsonEncode(_group), 200);
          case 'GET /groups/$_groupId/bills':
            return http.Response(jsonEncode(saved == null ? [] : [saved]), 200);
          case 'POST /groups/$_groupId/bills':
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            expect(body['totalCents'], 101);
            expect(body['payerId'], 'payer');
            expect(body['participantIds'], ['debtor']);
            expect(request.headers['Idempotency-Key'], isNotEmpty);
            saved = {..._bill, 'billDate': body['billDate']};
            return http.Response(jsonEncode(saved), 201);
          case 'GET /groups/$_groupId/bills/saved-bill':
            return http.Response(jsonEncode(saved), 200);
          case 'GET /groups/$_groupId/summary':
            return http.Response(
              jsonEncode({
                'groupId': _groupId,
                'currency': 'HKD',
                'generatedAt': '2026-12-02T00:00:00Z',
                'text': summaryText,
              }),
              200,
            );
          default:
            throw StateError(
              'Unexpected core workflow request: ${request.method} ${request.url.path}',
            );
        }
      });
      await tester.pumpWidget(
        SessionScope(
          session: session,
          child: const MaterialApp(home: GroupScreen(groupId: _groupId)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Server error'), findsOneWidget);
      await tester.tap(find.byTooltip('Refresh group'));
      await tester.pumpAndSettle();
      expect(
        find.text('No bills yet. Saved HKD bills will appear here.'),
        findsOneWidget,
      );
      await _tap(tester, find.text('Add bill'));
      await _tap(tester, find.text('Save bill'));
      expect(find.text('Enter a description.'), findsOneWidget);
      expect(find.text('Select at least one person.'), findsOneWidget);
      expect(saved, isNull);
      final description = find.widgetWithText(TextFormField, 'Description');
      final total = find.widgetWithText(TextFormField, 'Total');
      await tester.ensureVisible(description);
      await tester.enterText(description, 'Dinner');
      await tester.ensureVisible(total);
      await tester.enterText(total, '1.01');
      final payer = find.byType(DropdownButtonFormField<String>);
      await _tap(tester, payer);
      await _tap(tester, find.text('Demo A - participant 1').last);
      await _tap(tester, find.widgetWithText(CheckboxListTile, 'Demo B'));
      await _tap(tester, find.text('Save bill'));
      expect(find.text('Bill details'), findsOneWidget);
      expect(find.text('Saved equal shares'), findsOneWidget);
      expect(
        find.text('The payer is not included in this split.'),
        findsOneWidget,
      );
      expect(find.text('HKD 1.01'), findsWidgets);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Preview & share summary'));
      expect(find.text(summaryText), findsOneWidget);
      expect(find.text('Copy summary'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await session.signOut();
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}
