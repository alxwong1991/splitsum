import 'package:flutter/material.dart';

import '../../../shared/widgets/app_page.dart';
import '../../../shared/widgets/content_card.dart';
import '../../../shared/widgets/info_note.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/section_title.dart';
import '../../../shared/widgets/request_status.dart';
import '../models/bill.dart';
import '../state/bill_editor_controller.dart';
import '../state/bills_controller.dart';
import '../widgets/bill_fields.dart';

class AddBillScreen extends StatefulWidget {
  const AddBillScreen({super.key, required this.controller, this.bill});
  final BillsController controller;
  final Bill? bill;

  @override
  State<AddBillScreen> createState() => _AddBillScreenState();
}

class _AddBillScreenState extends State<AddBillScreen> {
  final _form = GlobalKey<FormState>();
  final _description = TextEditingController();
  final _total = TextEditingController();
  final _selected = <String>{};
  late BillEditorController _editor;
  Bill? _original;
  String? _payer;
  String? _selectionError;
  DateTime _date = DateUtils.dateOnly(DateTime.now());
  int _revision = 0;
  bool _allowLeave = false;
  BillsController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _initialize(widget.bill);
  }

  void _initialize(Bill? bill) {
    _original = bill;
    _description.text = bill?.description ?? '';
    _total.text = bill == null ? '' : formatCents(bill.totalCents);
    _date = bill?.billDate ?? DateUtils.dateOnly(DateTime.now());
    _payer = bill?.payer.id;
    _selected
      ..clear()
      ..addAll(bill?.shares.map((share) => share.participant.id) ?? []);
    _selectionError = null;
    _editor = BillEditorController(
      controller.session,
      controller.groupId,
      bill,
    );
  }

  @override
  void dispose() {
    _editor.dispose();
    _description.dispose();
    _total.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final valid = _form.currentState!.validate();
    setState(() {
      _selectionError = _selected.isEmpty
          ? 'Select at least one person.'
          : null;
    });
    if (!valid || _selected.isEmpty) return;
    final result = await _editor.save(
      BillInput(
        description: _description.text.trim(),
        date: _date,
        totalCents: parseHkdCents(_total.text)!,
        payerId: _payer!,
        participantIds: _selected,
      ),
    );
    if (mounted && result != null) {
      setState(() => _allowLeave = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop(result);
      });
    }
  }

  Future<void> _reload() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reload latest data?'),
        content: const Text(
          'Your current form changes will be discarded. '
          'Review the latest saved data before trying again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep editing'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Reload'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    await controller.load(billId: _original?.id);
    if (!mounted || controller.error != null) return;
    setState(() {
      _editor.dispose();
      _form.currentState?.reset();
      _initialize(widget.bill == null ? null : controller.bill);
      _revision++;
    });
  }

  Future<void> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave this bill?'),
        content: Text(
          _editor.awaitingRetry
              ? 'The save may have completed. Check bill history before entering '
                    'another bill. This retry key is not kept after you leave.'
              : 'Any unsaved form changes will be lost.',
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
    if (!mounted || leave != true) return;
    setState(() => _allowLeave = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.pop(context);
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_editor, controller]),
    builder: (context, _) {
      final detail = controller.groupDetail;
      final editing = _original != null;
      final allowed =
          detail != null &&
          (!editing ||
              (detail.group.isOwner && !detail.group.hasEverHadSettlement));
      final enabled =
          allowed &&
          !controller.loading &&
          controller.error == null &&
          !_editor.busy &&
          !_editor.completed &&
          !_editor.awaitingRetry &&
          !_editor.needsReload;
      final payerOptions =
          detail?.participants
              .where(
                (person) =>
                    !person.archived || person.id == _original?.payer.id,
              )
              .toList() ??
          [];
      final previous =
          _original?.shares.map((share) => share.participant.id).toSet() ??
          <String>{};
      final splitOptions =
          detail?.participants
              .where(
                (person) => !person.archived || previous.contains(person.id),
              )
              .toList() ??
          [];
      return PopScope(
        canPop: _allowLeave,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && !_editor.busy && !controller.loading) _confirmLeave();
        },
        child: AppPage(
          title: editing ? 'Edit bill' : 'Add bill',
          navigationLocked: _editor.busy || controller.loading,
          children: [
            PageHeader(
              title: editing
                  ? 'Update your shared bill.'
                  : 'One bill.\nA fair share.',
              subtitle: detail?.group.name ?? 'Group',
              icon: Icons.receipt_long_outlined,
            ),
            if (!allowed)
              const InfoNote(
                text:
                    'Bill changes are unavailable. Only the owner can edit bills; '
                    'settlement history permanently locks editing and deletion.',
              ),
            Form(
              key: _form,
              child: BillFields(
                key: ValueKey(_revision),
                description: _description,
                total: _total,
                date: _date,
                participants: payerOptions,
                payer: _payer,
                enabled: enabled,
                onDateChanged: (value) => setState(() => _date = value),
                onPayerChanged: (value) => setState(() => _payer = value),
              ),
            ),
            SectionTitle('Split between (${_selected.length} selected)'),
            ContentCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextButton(
                    onPressed: enabled
                        ? () => setState(() {
                            _selected
                              ..clear()
                              ..addAll(splitOptions.map((person) => person.id));
                            _selectionError = null;
                          })
                        : null,
                    child: const Text('Select all'),
                  ),
                  for (final person in splitOptions)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(person.name),
                      subtitle: Text(
                        'Participant ${person.position + 1}${person.archived ? ' - archived' : ''}',
                      ),
                      value: _selected.contains(person.id),
                      onChanged: !enabled
                          ? null
                          : (value) => setState(() {
                              value == true
                                  ? _selected.add(person.id)
                                  : _selected.remove(person.id);
                              _selectionError = null;
                            }),
                    ),
                ],
              ),
            ),
            if (_selectionError != null)
              Text(
                _selectionError!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            const SizedBox(height: 16),
            const InfoNote(
              text:
                  'One payer, equal shares. The payer can be excluded. '
                  'The backend calculates exact shares in cents when you save.',
            ),
            const SizedBox(height: 16),
            RequestStatus(
              loading: controller.loading,
              busy: _editor.busy,
              error: _editor.awaitingRetry
                  ? null
                  : _editor.error ?? controller.error,
              onRetry: _reload,
            ),
            if (_editor.awaitingRetry)
              Text(
                _editor.error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed:
                  _editor.busy ||
                      _editor.completed ||
                      controller.loading ||
                      _editor.needsReload ||
                      controller.error != null ||
                      !allowed
                  ? null
                  : _save,
              child: Text(
                _editor.awaitingRetry
                    ? 'Retry same save'
                    : editing
                    ? 'Save changes'
                    : 'Save bill',
              ),
            ),
            if (!_editor.awaitingRetry && !_editor.busy)
              TextButton.icon(
                onPressed: controller.loading ? null : _reload,
                icon: const Icon(Icons.refresh),
                label: const Text('Reload latest (discard form changes)'),
              ),
          ],
        ),
      );
    },
  );
}
