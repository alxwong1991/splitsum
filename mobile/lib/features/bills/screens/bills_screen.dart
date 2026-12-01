import 'package:flutter/material.dart';

import '../../../shared/widgets/app_page.dart';
import '../../../shared/widgets/content_card.dart';
import '../../../shared/widgets/info_note.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/section_title.dart';
import '../../auth/state/session_scope.dart';
import '../../groups/widgets/groups_status.dart';
import '../models/bill.dart';
import '../state/bills_controller.dart';
import 'add_bill_screen.dart';
import 'bill_details_screen.dart';

class BillsScreen extends StatefulWidget {
  const BillsScreen({super.key, required this.groupId});
  final String groupId;

  @override
  State<BillsScreen> createState() => _BillsScreenState();
}

class _BillsScreenState extends State<BillsScreen> with WidgetsBindingObserver {
  BillsController? _controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller ??= BillsController(SessionScope.of(context)!, widget.groupId)
      ..load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        ModalRoute.of(context)?.isCurrent == true) {
      _controller?.load();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _open(String billId) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) =>
            BillDetailsScreen(controller: _controller!, billId: billId),
      ),
    );
    if (mounted) await _controller!.load();
  }

  Future<void> _add() async {
    final result = await Navigator.of(context).push<Bill>(
      MaterialPageRoute<Bill>(
        builder: (_) => AddBillScreen(controller: _controller!),
      ),
    );
    if (!mounted) return;
    if (result != null) {
      await _open(result.id);
    } else {
      await _controller!.load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller!;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => AppPage(
        title: 'Bills',
        actions: [
          IconButton(
            tooltip: 'Refresh bill history',
            onPressed: controller.loading ? null : controller.load,
            icon: const Icon(Icons.refresh),
          ),
        ],
        children: [
          PageHeader(
            title: controller.groupDetail?.group.name ?? 'Shared bills',
            subtitle: 'Saved HKD bills, newest bill date first.',
            icon: Icons.receipt_long_outlined,
          ),
          GroupsStatus(
            loading: controller.loading,
            busy: controller.busy,
            error: controller.error,
            onRetry: controller.load,
          ),
          if (controller.groupDetail != null) ...[
            FilledButton.icon(
              onPressed:
                  controller.canCreate &&
                      controller.groupDetail!.participants.any(
                        (person) => !person.archived,
                      )
                  ? _add
                  : null,
              icon: const Icon(Icons.add),
              label: const Text('Add bill'),
            ),
            if (!controller.groupDetail!.participants.any(
              (person) => !person.archived,
            ))
              const InfoNote(
                text: 'Add yourself or invite participants before recording a bill.',
              ),
          ],
          if (controller.groupDetail?.group.isOwner == false)
            const InfoNote(
              text: 'You can add and view bills. Only the group owner can edit or delete them.',
            ),
          const SectionTitle('Bill history'),
          if (controller.bills?.isEmpty == true)
            const InfoNote(text: 'No bills yet. Saved bills will appear here.'),
          for (final bill in controller.bills ?? <Bill>[]) ...[
            ContentCard(
              onTap: controller.loading || controller.error != null
                  ? null
                  : () => _open(bill.id),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    bill.description,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'HKD ${formatCents(bill.totalCents)}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${MaterialLocalizations.of(context).formatMediumDate(bill.billDate)} | Paid by ${bill.payer.name}',
                  ),
                  Text('${bill.shares.length} equal shares'),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}
