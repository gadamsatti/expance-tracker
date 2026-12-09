import 'package:expense_tracker/main.dart';
import 'package:expense_tracker/models.dart';
import 'package:expense_tracker/store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<AppStore> pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);
  final store = AppStore(MemoryStorage());
  await store.load();
  await tester.pumpWidget(ExpenseTrackerApp(store: store));
  await tester.pumpAndSettle();
  return store;
}

void main() {
  testWidgets('adds an expense with the keypad and shows it on home', (tester) async {
    final store = await pumpApp(tester);
    expect(find.text('Start tracking'), findsOneWidget);

    await tester.tap(find.byTooltip('Add transaction'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('key_1')));
    await tester.tap(find.byKey(const Key('key_5')));
    await tester.tap(find.byKey(const Key('key_0')));
    await tester.tap(find.byKey(const Key('key_+')));
    await tester.tap(find.byKey(const Key('key_5')));
    await tester.tap(find.byKey(const Key('key_0')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('cat_Groceries')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('saveButton')));
    await tester.pumpAndSettle();

    expect(store.txns, hasLength(1));
    expect(store.txns.single.amount, 200);
    expect(store.txns.single.type, TxnType.expense);
    expect(store.category(store.txns.single.categoryId)!.name, 'Groceries');
    expect(find.text('Groceries'), findsWidgets);
    expect(store.balance(store.account('cash')!), -200);
  });

  testWidgets('save without category shows an error and keeps the page', (tester) async {
    final store = await pumpApp(tester);
    await tester.tap(find.byTooltip('Add transaction'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('key_9')));
    await tester.tap(find.byKey(const Key('saveButton')));
    await tester.pump();
    expect(find.text('Pick a category'), findsOneWidget);
    expect(store.txns, isEmpty);
    await tester.pumpAndSettle(const Duration(seconds: 3));
  });

  testWidgets('quick-add income with repeat creates a recurring rule', (tester) async {
    final store = await pumpApp(tester);
    await tester.tap(find.byTooltip('Add transaction'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Income').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('key_5')));
    await tester.tap(find.byKey(const Key('key_0')));
    await tester.tap(find.byKey(const Key('key_0')));
    await tester.tap(find.byKey(const Key('cat_Salary')));
    await tester.scrollUntilVisible(find.text('Monthly'), 100, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Monthly'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('saveButton')));
    await tester.pumpAndSettle();

    expect(store.txns.single.type, TxnType.income);
    expect(store.recurring.single.frequency, Frequency.monthly);
    expect(store.txns.single.recurringId, store.recurring.single.id);
  });

  testWidgets('all tabs render', (tester) async {
    await pumpApp(tester);
    for (final label in ['Activity', 'Accounts', 'Insights', 'More', 'Home']) {
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    await tester.tap(find.text('Accounts').last);
    await tester.pumpAndSettle();
    expect(find.text('Net worth'), findsOneWidget);
  });
}
