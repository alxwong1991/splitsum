import 'package:flutter/material.dart';

import '../../../shared/widgets/content_card.dart';
import '../../../shared/widgets/info_note.dart';
import '../../../shared/widgets/request_status.dart';
import '../../../shared/widgets/section_title.dart';
import '../../bills/models/bill.dart';
import '../models/settlement.dart';
import '../state/settlements_controller.dart';

class BalancesPanel extends StatelessWidget {
  const BalancesPanel({
    super.key,
    required this.controller,
    required this.enabled,
    required this.onRecord,
  });

  final SettlementsController controller;
  final bool enabled;
  final ValueChanged<DirectBalance> onRecord;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const InfoNote(
        text:
            'Direct debts only: opposite debts and debts through other people '
            'are not combined or simplified. Settlements reduce the matching '
            'debt; they are not new expenses.',
      ),
      RequestStatus(
        loading: controller.loading,
        busy: false,
        error: controller.error,
        onRetry: controller.load,
      ),
      if (controller.detail?.group.isOwner == false)
        const InfoNote(text: 'Only the group owner can record settlements.'),
      const SectionTitle('Outstanding balances'),
      if (controller.balances?.isEmpty == true && controller.error == null)
        const InfoNote(
          text: 'No outstanding direct debts. Everyone is settled up.',
        ),
      for (final debt in controller.balances ?? <DirectBalance>[]) ...[
        ContentCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('${controller.personLabel(debt.from)} owes'),
              const SizedBox(height: 4),
              Text(controller.personLabel(debt.to)),
              const SizedBox(height: 12),
              Text(
                'HKD ${formatCents(debt.amountCents)}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (controller.detail?.group.isOwner == true) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: enabled && controller.canRecord
                      ? () => onRecord(debt)
                      : null,
                  icon: const Icon(Icons.payments_outlined),
                  label: const Text('Record settlement'),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
      ],
      const SectionTitle('Settlement history'),
      if (controller.settlements?.isEmpty == true && controller.error == null)
        const InfoNote(text: 'No payments recorded yet.'),
      for (final settlement in controller.settlements ?? <Settlement>[]) ...[
        ContentCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('${controller.personLabel(settlement.from)} paid'),
              Text(controller.personLabel(settlement.to)),
              const SizedBox(height: 8),
              Text(
                'HKD ${formatCents(settlement.amountCents)}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(
                'Recorded ${MaterialLocalizations.of(context).formatMediumDate(settlement.createdAt.toLocal())} '
                '${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(settlement.createdAt.toLocal()))}',
              ),
              const Text('Manually recorded, not payment verification.'),
            ],
          ),
        ),
        const SizedBox(height: 12),
      ],
    ],
  );
}
