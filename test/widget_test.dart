import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:med_tracker/models/dose_record.dart';
import 'package:med_tracker/widgets/status_chip.dart';

void main() {
  testWidgets('StatusChip renders correct label for each dose status',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              StatusChip(status: DoseStatus.taken),
              StatusChip(status: DoseStatus.pending),
              StatusChip(status: DoseStatus.skipped),
              StatusChip(status: DoseStatus.missed),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Taken'), findsOneWidget);
    expect(find.text('Pending'), findsOneWidget);
    expect(find.text('Skipped'), findsOneWidget);
    expect(find.text('Missed'), findsOneWidget);
  });
}
