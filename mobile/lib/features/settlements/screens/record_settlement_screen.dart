import 'package:flutter/material.dart';

import '../../../shared/widgets/app_page.dart';
import '../../../shared/widgets/content_card.dart';
import '../../../shared/widgets/info_note.dart';
import '../../bills/models/bill.dart';
import '../state/settlement_editor_controller.dart';
import '../state/settlements_controller.dart';
import '../models/settlement.dart';

class RecordSettlementScreen extends StatefulWidget {
  const RecordSettlementScreen({
    super.key,
    required this.controller,
    required this.debt,
  });

  final SettlementsController controller;
  final DirectBalance debt;

  @override
  State<RecordSettlementScreen> createState() => _RecordSettlementScreenState();
}

class _RecordSettlementScreenState extends State<RecordSettlementScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _amount;
  late final SettlementEditorController _editor;
  bool _allowLeave = false;
  bool _confirming = false;

  int get _maximum => widget.debt.amountCents > 2147483647
      ? 2147483647
      : widget.debt.amountCents;

  @override
  void initState() {
    super.initState();
    _amount = TextEditingController(text: formatCents(_maximum));
    _editor = SettlementEditorController(
      widget.controller.session,
      widget.controller.groupId,
      widget.debt,
    );
  }

  @override
  void dispose() {
    _amount.dispose();
    _editor.dispose();
    super.dispose();
  }

  Future<void> _leave() async {
    if (_editor.busy || _confirming || _allowLeave) return;
    _confirming = true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave settlement form?'),
        content: Text(
          _editor.awaitingRetry
              ? 'The settlement may already be recorded. Its retry key is not '
                    'saved when you leave. Check settlement history and balances '
                    'before recording it again.'
              : 'Your unsaved form changes will be lost.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Stay'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    _confirming = false;
    if (!mounted || confirmed != true) return;
    setState(() => _allowLeave = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.pop(context);
    });
  }

  Future<void> _save() async {
    if (!_editor.awaitingRetry && !_form.currentState!.validate()) return;
    final amount = parseHkdCents(_amount.text);
    if (amount == null) return;
    final result = await _editor.save(amount);
    if (!mounted || result == null) return;
    setState(() => _allowLeave = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.pop(context, result);
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _editor,
    builder: (context, _) {
      final enabled =
          !_editor.busy &&
          !_editor.awaitingRetry &&
          !_editor.needsReload &&
          !_editor.completed;
      return PopScope(
        canPop: _allowLeave,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _leave();
        },
        child: AppPage(
          title: 'Record settlement',
          navigationLocked: _editor.busy,
          children: [
            Text(
              'Payment made outside SplitSum',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            ContentCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'From: ${widget.controller.personLabel(widget.debt.from)}',
                  ),
                  const SizedBox(height: 8),
                  Text('To: ${widget.controller.personLabel(widget.debt.to)}'),
                  const SizedBox(height: 12),
                  Text(
                    'Outstanding: HKD ${formatCents(widget.debt.amountCents)}',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Form(
              key: _form,
              child: TextFormField(
                controller: _amount,
                enabled: enabled,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Amount paid (HKD)',
                ),
                validator: (value) {
                  final amount = parseHkdCents(value ?? '');
                  if (amount == null) {
                    return 'Enter HKD 0.01-21,474,836.47 with up to 2 decimal places.';
                  }
                  if (amount > widget.debt.amountCents) {
                    return 'Amount cannot exceed the outstanding direct debt.';
                  }
                  return null;
                },
              ),
            ),
            TextButton(
              onPressed: enabled
                  ? () => setState(() => _amount.text = formatCents(_maximum))
                  : null,
              child: Text(
                widget.debt.amountCents > _maximum
                    ? 'Use maximum per payment'
                    : 'Use full outstanding amount',
              ),
            ),
            const InfoNote(
              text:
                  'Record only a payment already made outside the app. '
                  'SplitSum does not transfer money or verify payment. Partial '
                  'payments are allowed; overpayments are rejected.',
            ),
            const InfoNote(
              text:
                  'Settlements cannot currently be edited or deleted. Recording '
                  'the first settlement permanently locks all bill editing and '
                  'deletion in this group. Check the people and amount carefully.',
            ),
            if (_editor.busy) const LinearProgressIndicator(),
            if (_editor.error != null) ...[
              const SizedBox(height: 12),
              Text(
                _editor.error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed:
                  _editor.busy || _editor.needsReload || _editor.completed
                  ? null
                  : _save,
              icon: const Icon(Icons.check),
              label: Text(
                _editor.awaitingRetry
                    ? 'Retry same save'
                    : 'Confirm recorded payment',
              ),
            ),
            if (_editor.needsReload)
              TextButton(
                onPressed: _leave,
                child: const Text('Return to balances and refresh'),
              ),
          ],
        ),
      );
    },
  );
}
