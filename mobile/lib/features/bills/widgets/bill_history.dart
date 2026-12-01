import 'package:flutter/material.dart';

import '../../../shared/widgets/content_card.dart';
import '../../../shared/widgets/info_note.dart';
import '../../../shared/widgets/section_title.dart';
import '../models/bill.dart';
import '../state/bills_controller.dart';

class BillHistory extends StatelessWidget {
  const BillHistory({
    super.key,
    required this.controller,
    required this.enabled,
    required this.onAdd,
    required this.onOpen,
    required this.onPeople,
  });

  final BillsController controller;
  final bool enabled;
  final VoidCallback onAdd;
  final ValueChanged<String> onOpen;
  final VoidCallback onPeople;

  @override
  Widget build(BuildContext context) {
    final hasParticipants = controller.groupDetail!.participants.any(
      (person) => !person.archived,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          onPressed: enabled && controller.canCreate && hasParticipants
              ? onAdd
              : null,
          icon: const Icon(Icons.add),
          label: const Text('Add bill'),
        ),
        if (!hasParticipants) ...[
          const InfoNote(
            text: 'Add yourself or invite people before recording a bill.',
          ),
          TextButton(
            onPressed: enabled ? onPeople : null,
            child: const Text('Manage people'),
          ),
        ],
        if (!controller.groupDetail!.group.isOwner)
          const InfoNote(
            text: 'You can add and view bills. Only the owner can edit or delete them.',
          ),
        const SectionTitle('Bill history'),
        if (controller.bills?.isEmpty == true)
          const InfoNote(
            text: 'No bills yet. Saved HKD bills will appear here.',
          ),
        for (final bill in controller.bills ?? <Bill>[]) ...[
          ContentCard(
            onTap: enabled ? () => onOpen(bill.id) : null,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        bill.description,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'HKD ${formatCents(bill.totalCents)}',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${MaterialLocalizations.of(context).formatMediumDate(bill.billDate)} | Paid by ${bill.payer.name}',
                      ),
                      Text('${bill.shares.length} equal shares'),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}
