import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:expense_tracker/main.dart';

void main() {
  testWidgets('adding an expense updates the list and total', (tester) async {
    await tester.pumpWidget(const ExpenseTrackerApp());
    expect(find.text('No expenses yet. Tap + to add one.'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('titleField')), 'Coffee');
    await tester.enterText(find.byKey(const Key('amountField')), '120');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    expect(find.text('Coffee'), findsOneWidget);
    expect(find.text('₹120.00'), findsNWidgets(2));
  });
}
