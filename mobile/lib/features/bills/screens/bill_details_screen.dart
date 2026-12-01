import 'package:flutter/material.dart';

import '../../../shared/widgets/app_page.dart';
import '../../../shared/widgets/content_card.dart';
import '../../../shared/widgets/info_note.dart';
import '../../../shared/widgets/person_row.dart';
import '../../../shared/widgets/section_title.dart';
import '../../../shared/widgets/request_status.dart';
import '../models/bill.dart';
import '../state/bills_controller.dart';
import '../widgets/bill_summary_card.dart';
import 'add_bill_screen.dart';

class BillDetailsScreen extends StatefulWidget {
  const BillDetailsScreen({
    super.key,
    required this.controller,
    required this.billId,
  });
  final BillsController controller;
  final String billId;

  @override
  State<BillDetailsScreen> createState() => _BillDetailsScreenState();
}

class _BillDetailsScreenState extends State<BillDetailsScreen>
    with WidgetsBindingObserver {
  BillsController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  Future<void> _load() => controller.load(billId: widget.billId);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        ModalRoute.of(context)?.isCurrent == true) {
      _load();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _edit(Bill bill) async {
    await Navigator.of(context).push<Bill>(
      MaterialPageRoute<Bill>(
        builder: (_) => AddBillScreen(controller: controller, bill: bill),
      ),
    );
    if (mounted) await _load();
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete bill?'),
        content: const Text(
          'This removes the bill from history and outstanding balances. '
          'A record is retained in the database. You cannot restore it in the app.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep bill'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete bill'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    final removed = await controller.remove();
    if (mounted && removed) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final bill = controller.bill?.id == widget.billId
          ? controller.bill
          : null;
      final group = controller.groupDetail?.group;
      return PopScope(
        canPop: !controller.busy,
        child: AppPage(
          title: 'Bill details',
          navigationLocked: controller.busy,
          actions: [
            IconButton(
              tooltip: 'Refresh bill',
              onPressed: controller.loading || controller.busy ? null : _load,
              icon: const Icon(Icons.refresh),
            ),
          ],
          children: [
            RequestStatus(
              loading: controller.loading,
              busy: controller.busy,
              error: controller.error,
              onRetry: _load,
            ),
            if (bill != null) ...[
              BillSummaryCard(
                amount: 'HKD ${formatCents(bill.totalCents)}',
                payer:
                    '${bill.payer.name}${bill.payer.archived ? ' (archived)' : ''}',
                date: MaterialLocalizations.of(context)
                    .formatMediumDate(bill.billDate),
                label: bill.description,
              ),
              const SectionTitle('Saved equal shares'),
              ContentCard(
                child: Column(
                  children: [
                    for (final share in bill.shares)
                      PersonRow(
                        name:
                            '${share.participant.name}${share.participant.id == group?.selfParticipantId ? ' (you)' : ''}${share.participant.archived ? ' (archived)' : ''}',
                        subtitle: share.participant.id == bill.payer.id
                            ? 'Payer\'s own share'
                            : 'Original bill share owed to ${bill.payer.name}',
                        amount: 'HKD ${formatCents(share.amountCents)}',
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (!bill.shares.any(
                (share) => share.participant.id == bill.payer.id,
              ))
                const InfoNote(
                  text: 'The payer is not included in this split.',
                ),
              const InfoNote(
                text:
                    'These are the original saved shares, not outstanding balances '
                    'after settlements. No payment is transferred or verified.',
              ),
              if (group?.hasEverHadSettlement == true)
                const InfoNote(
                  text: 'Settlement history permanently locks bill editing and deletion in this group.',
                ),
              if (group?.isOwner == true) ...[
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  onPressed: controller.canEdit ? () => _edit(bill) : null,
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit bill'),
                ),
                TextButton.icon(
                  onPressed: controller.canEdit ? _delete : null,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Delete bill'),
                ),
              ],
            ],
          ],
        ),
      );
    },
  );
}
