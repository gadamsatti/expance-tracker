import 'package:material_ui/material_ui.dart';

void main() => runApp(const ExpenseTrackerApp());

class ExpenseTrackerApp extends StatelessWidget {
  const ExpenseTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Expense Tracker',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      home: const ExpenseListPage(),
    );
  }
}

class Expense {
  Expense({required this.title, required this.amount, required this.date});

  final String title;
  final double amount;
  final DateTime date;
}

class ExpenseListPage extends StatefulWidget {
  const ExpenseListPage({super.key});

  @override
  State<ExpenseListPage> createState() => _ExpenseListPageState();
}

class _ExpenseListPageState extends State<ExpenseListPage> {
  final List<Expense> _expenses = [];

  double get _total => _expenses.fold(0, (sum, e) => sum + e.amount);

  Future<void> _addExpense() async {
    final expense = await showDialog<Expense>(
      context: context,
      builder: (_) => const _AddExpenseDialog(),
    );
    if (expense != null) {
      setState(() => _expenses.insert(0, expense));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Expense Tracker')),
      body: Column(
        children: [
          Card(
            margin: const EdgeInsets.all(16),
            child: ListTile(
              title: const Text('Total spent'),
              trailing: Text(
                '₹${_total.toStringAsFixed(2)}',
                key: const Key('total'),
                style: theme.textTheme.headlineSmall,
              ),
            ),
          ),
          Expanded(
            child: _expenses.isEmpty
                ? const Center(child: Text('No expenses yet. Tap + to add one.'))
                : ListView.builder(
                    itemCount: _expenses.length,
                    itemBuilder: (context, i) {
                      final e = _expenses[i];
                      return Dismissible(
                        key: ObjectKey(e),
                        onDismissed: (_) => setState(() => _expenses.removeAt(i)),
                        background: Container(color: theme.colorScheme.errorContainer),
                        child: ListTile(
                          leading: const Icon(Icons.receipt_long),
                          title: Text(e.title),
                          subtitle: Text(
                            '${e.date.day}/${e.date.month}/${e.date.year}',
                          ),
                          trailing: Text('₹${e.amount.toStringAsFixed(2)}'),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _addExpense,
        tooltip: 'Add expense',
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _AddExpenseDialog extends StatefulWidget {
  const _AddExpenseDialog();

  @override
  State<_AddExpenseDialog> createState() => _AddExpenseDialogState();
}

class _AddExpenseDialogState extends State<_AddExpenseDialog> {
  final _title = TextEditingController();
  final _amount = TextEditingController();

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    super.dispose();
  }

  void _save() {
    final amount = double.tryParse(_amount.text.trim());
    if (_title.text.trim().isEmpty || amount == null || amount <= 0) return;
    Navigator.of(context).pop(
      Expense(title: _title.text.trim(), amount: amount, date: DateTime.now()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add expense'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const Key('titleField'),
            controller: _title,
            decoration: const InputDecoration(labelText: 'What for?'),
          ),
          TextField(
            key: const Key('amountField'),
            controller: _amount,
            decoration: const InputDecoration(labelText: 'Amount'),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Add')),
      ],
    );
  }
}
