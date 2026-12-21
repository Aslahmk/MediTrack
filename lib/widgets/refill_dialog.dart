import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/utils/date_utils.dart';
import '../core/utils/validators.dart';
import '../models/medicine.dart';
import '../providers/app_providers.dart';

Future<void> showRefillDialog(
  BuildContext context,
  WidgetRef ref,
  Medicine medicine,
) async {
  final qtyController = TextEditingController();
  final noteController = TextEditingController();
  final formKey = GlobalKey<FormState>();

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Refill ${medicine.name}'),
      content: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Current stock: ${AppDateUtils.formatStock(medicine.availableStock)} units',
              style: Theme.of(ctx).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: qtyController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Quantity added',
                hintText: 'e.g., 30',
              ),
              validator: (v) => AppValidators.positiveNumber(
                v,
                field: 'Refill quantity',
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: noteController,
              decoration: const InputDecoration(
                labelText: 'Note (optional)',
                hintText: 'Pharmacy refill',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (formKey.currentState?.validate() == true) {
              Navigator.of(ctx).pop(true);
            }
          },
          child: const Text('Save Refill'),
        ),
      ],
    ),
  );

  if (confirmed == true && medicine.id != null) {
    final qty = double.parse(qtyController.text.trim());
    final updated = await ref.read(appActionsProvider).recordRefill(
          medicineId: medicine.id!,
          quantity: qty,
          note: noteController.text.trim(),
        );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Stock updated to ${AppDateUtils.formatStock(updated.availableStock)} units.',
          ),
        ),
      );
    }
  }
}
