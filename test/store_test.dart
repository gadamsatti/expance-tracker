import 'package:expense_tracker/models.dart';
import 'package:expense_tracker/store.dart';
import 'package:expense_tracker/ui/add_txn.dart' show evaluate;
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('seeds default accounts and categories', () async {
    final store = AppStore(MemoryStorage());
    await store.load();
    expect(store.accounts.map((a) => a.name), containsAll(['Cash', 'Bank']));
    expect(store.categoriesFor(TxnType.expense), isNotEmpty);
    expect(store.categoriesFor(TxnType.income), isNotEmpty);
  });

  test('persists and reloads data', () async {
    final storage = MemoryStorage();
    final store = AppStore(storage);
    await store.load();
    store.addTxn(Txn(id: 't1', type: TxnType.expense, amount: 250, accountId: 'cash', categoryId: 'c0', date: DateTime(2026, 1, 5), photos: ['/x.jpg']));
    await Future<void>.delayed(Duration.zero);
    final again = AppStore(storage);
    await again.load();
    expect(again.txns.single.amount, 250);
    expect(again.txns.single.photos, ['/x.jpg']);
  });

  test('balances handle income, expense, transfers and credit cards', () async {
    final store = AppStore(MemoryStorage());
    await store.load();
    final card = Account(id: 'cc', name: 'Card', type: AccountType.creditCard, creditLimit: 50000);
    store.upsertAccount(card);
    final bank = store.account('bank')!..openingBalance = 10000;
    final d = DateTime(2026, 1, 1);
    store.addTxn(Txn(id: '1', type: TxnType.income, amount: 5000, accountId: 'bank', categoryId: 'c18', date: d));
    store.addTxn(Txn(id: '2', type: TxnType.expense, amount: 2000, accountId: 'cc', categoryId: 'c0', date: d));
    store.addTxn(Txn(id: '3', type: TxnType.transfer, amount: 1500, accountId: 'bank', toAccountId: 'cc', date: d));
    expect(store.balance(bank), 13500);
    expect(store.balance(card), 500); // still owed
    expect(store.netWorth, 13500 - 500);
  });

  test('recurring rules create due transactions and keep month-end days', () async {
    final store = AppStore(MemoryStorage());
    await store.load();
    final r = Recurring(
      id: 'r1',
      type: TxnType.expense,
      amount: 999,
      accountId: 'bank',
      categoryId: 'c6',
      frequency: Frequency.monthly,
      startDate: DateTime(2026, 1, 31),
      nextDate: DateTime(2026, 1, 31),
    );
    store.recurring.add(r);
    final created = store.processRecurring(now: DateTime(2026, 4, 15));
    expect(created, 3); // Jan 31, Feb 28, Mar 31
    expect(store.txns.where((t) => t.recurringId == 'r1').map((t) => t.date.day).toList()..sort(), [28, 31, 31]);
    expect(r.nextDate, DateTime(2026, 4, 30));
    expect(store.processRecurring(now: DateTime(2026, 4, 15)), 0);
  });

  test('recurring stops after end date', () async {
    final store = AppStore(MemoryStorage());
    await store.load();
    final r = Recurring(
      id: 'r2', type: TxnType.income, amount: 10, accountId: 'cash', categoryId: 'c18',
      frequency: Frequency.weekly, startDate: DateTime(2026, 1, 1), nextDate: DateTime(2026, 1, 1),
      endDate: DateTime(2026, 1, 20),
    );
    store.recurring.add(r);
    expect(store.processRecurring(now: DateTime(2026, 3, 1)), 3);
    expect(r.active, isFalse);
  });

  test('calculator evaluates expressions', () {
    expect(evaluate('120'), 120);
    expect(evaluate('100+50×2'), 200);
    expect(evaluate('90÷3-10'), 20);
    expect(evaluate('12.5+'), 12.5);
    expect(evaluate(''), isNull);
    expect(evaluate('5÷0'), isNull);
  });
}
