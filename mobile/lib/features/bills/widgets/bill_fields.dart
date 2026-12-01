import 'package:flutter/material.dart';

import '../../groups/models/group.dart';
import '../models/bill.dart';

class BillFields extends StatelessWidget {
  const BillFields({
    super.key,
    required this.description,
    required this.total,
    required this.date,
    required this.participants,
    required this.onDateChanged,
    required this.onPayerChanged,
    required this.payer,
    required this.enabled,
  });

  final TextEditingController description;
  final TextEditingController total;
  final DateTime date;
  final List<Participant> participants;
  final String? payer;
  final bool enabled;
  final ValueChanged<DateTime> onDateChanged;
  final ValueChanged<String?> onPayerChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextFormField(
        controller: description,
        enabled: enabled,
        maxLength: 120,
        decoration: const InputDecoration(
          labelText: 'Description',
          hintText: 'Dinner',
          prefixIcon: Icon(Icons.receipt_long_outlined),
        ),
        validator: (value) => value == null || value.trim().isEmpty
            ? 'Enter a description.'
            : null,
      ),
      const SizedBox(height: 16),
      OutlinedButton.icon(
        onPressed: !enabled
            ? null
            : () async {
                final selected = await showDatePicker(
                  context: context,
                  initialDate: date,
                  firstDate: DateTime(1),
                  lastDate: DateTime(9999, 12, 31),
                );
                if (context.mounted && selected != null) {
                  onDateChanged(selected);
                }
              },
        icon: const Icon(Icons.calendar_today_outlined),
        label: Text(MaterialLocalizations.of(context).formatMediumDate(date)),
      ),
      const SizedBox(height: 16),
      TextFormField(
        controller: total,
        enabled: enabled,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: const InputDecoration(
          labelText: 'Total',
          prefixText: 'HKD ',
          hintText: '100.00',
        ),
        validator: _validateTotal,
      ),
      const SizedBox(height: 16),
      DropdownButtonFormField<String>(
        initialValue: payer,
        isExpanded: true,
        decoration: const InputDecoration(
          labelText: 'Paid by',
          prefixIcon: Icon(Icons.person_outline),
        ),
        items: [
          for (final person in participants)
            DropdownMenuItem(
              value: person.id,
              child: Text(
                '${person.name} - participant ${person.position + 1}${person.archived ? ' (archived)' : ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: enabled ? onPayerChanged : null,
        validator: (value) => value == null ? 'Choose one payer.' : null,
      ),
    ],
  );

  static String? _validateTotal(String? value) {
    return value == null || parseHkdCents(value) == null
        ? 'Enter HKD 0.01-21,474,836.47 with up to 2 decimals.'
        : null;
  }
}
