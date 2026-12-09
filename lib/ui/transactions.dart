import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../store.dart';
import 'add_txn.dart';
import 'common.dart';

/// Month-by-month list of transactions with search and filters.
class TransactionsView extends StatefulWidget {
  const TransactionsView({super.key, this.accountId, this.categoryId, this.month, this.embedded = false});

  final String? accountId;
  final String? categoryId;
  final DateTime? month;

  /// When true, shows only the list (used inside the account detail page).
  final bool embedded;

  @override
  State<TransactionsView> createState() => _TransactionsViewState();
}

class _TransactionsViewState extends State<TransactionsView> {
  late DateTime _month = widget.month ?? DateTime(DateTime.now().year, DateTime.now().month);
  bool _allTime = false;
  TxnType? _type;
  String? _accountId;
  late final String? _categoryId = widget.categoryId;
  String _query = '';
  bool _searching = false;
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _accountId = widget.accountId;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _shiftMonth(int delta) => setState(() => _month = DateTime(_month.year, _month.month + delta));

  List<Txn> _filtered(AppStore store) {
    final from = _month;
    final to = DateTime(_month.year, _month.month + 1);
    final q = _query.toLowerCase();
    return store.txns.where((t) {
      if (!_allTime && (t.date.isBefore(from) || !t.date.isBefore(to))) return false;
      if (_type != null && t.type != _type) return false;
      if (_accountId != null && t.accountId != _accountId && t.toAccountId != _accountId) return false;
      if (_categoryId != null && t.categoryId != _categoryId) return false;
      if (q.isNotEmpty) {
        final hay = '${txnTitle(store, t)} ${t.note} ${store.account(t.accountId)?.name ?? ''} ${t.amount}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final theme = Theme.of(context);
    final list = _filtered(store);
    final income = store.total(list, TxnType.income);
    final expense = store.total(list, TxnType.expense);

    final groups = <DateTime, List<Txn>>{};
    for (final t in list) {
      groups.putIfAbsent(dateOnly(t.date), () => []).add(t);
    }

    final header = Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              IconButton(
                onPressed: _allTime ? null : () => _shiftMonth(-1),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _allTime = !_allTime),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: Text(
                      _allTime ? 'All time' : DateFormat('MMMM y').format(_month),
                      key: ValueKey('$_allTime$_month'),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
              IconButton(
                onPressed: _allTime ? null : () => _shiftMonth(1),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              _Stat(label: 'Income', value: income, color: typeColor(TxnType.income, brightness: theme.brightness)),
              _Stat(label: 'Expense', value: expense, color: typeColor(TxnType.expense, brightness: theme.brightness)),
              _Stat(label: 'Net', value: income - expense, color: theme.colorScheme.onSurface),
            ],
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Row(
            children: [
              for (final t in [null, ...TxnType.values])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(t == null ? 'All' : typeLabel(t)),
                    selected: _type == t,
                    onSelected: (_) => setState(() => _type = t),
                  ),
                ),
              if (!widget.embedded)
                InputChip(
                  avatar: const Icon(Icons.account_balance_wallet_outlined, size: 18),
                  label: Text(store.account(_accountId)?.name ?? 'All accounts'),
                  selected: _accountId != null,
                  onPressed: () async {
                    final a = await pickAccount(context, title: 'Filter by account');
                    if (a != null) setState(() => _accountId = a.id);
                  },
                  onDeleted: _accountId == null ? null : () => setState(() => _accountId = null),
                ),
            ],
          ),
        ),
      ],
    );

    final body = list.isEmpty
        ? ListView(
            children: [
              header,
              const SizedBox(height: 40),
              EmptyState(
                icon: Icons.receipt_long,
                title: _query.isEmpty ? 'No transactions here' : 'Nothing matches "$_query"',
                message: _query.isEmpty ? 'Tap + to add one. It takes two taps.' : null,
              ),
            ],
          )
        : ListView.builder(
            padding: const EdgeInsets.only(bottom: 100),
            itemCount: groups.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) return header;
              final day = groups.keys.elementAt(i - 1);
              final items = groups[day]!;
              final dayNet = items.fold<double>(0, (s, t) => s + switch (t.type) {
                    TxnType.income => t.amount,
                    TxnType.expense => -t.amount,
                    TxnType.transfer => 0,
                  });
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 2),
                    child: Row(
                      children: [
                        Text(dayLabel(day),
                            style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary)),
                        const Spacer(),
                        Text(money(store, dayNet, signed: true),
                            style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.outline)),
                      ],
                    ),
                  ),
                  for (final t in items)
                    Dismissible(
                      key: ValueKey('d${t.id}'),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        color: theme.colorScheme.errorContainer,
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 24),
                        child: Icon(Icons.delete, color: theme.colorScheme.onErrorContainer),
                      ),
                      onDismissed: (_) => deleteTxnWithUndo(context, t),
                      child: TxnTile(txn: t, onTap: () => openAddTxn(context, edit: t.copy())),
                    ),
                ],
              );
            },
          );

    if (widget.embedded) return body;

    return Scaffold(
      appBar: AppBar(
        title: _searching
            ? TextField(
                controller: _search,
                autofocus: true,
                decoration: const InputDecoration(hintText: 'Search notes, categories, amounts', border: InputBorder.none),
                onChanged: (v) => setState(() {
                  _query = v.trim();
                  if (_query.isNotEmpty) _allTime = true;
                }),
              )
            : Text(store.category(_categoryId)?.name ?? 'Transactions'),
        actions: [
          IconButton(
            icon: Icon(_searching ? Icons.close : Icons.search),
            onPressed: () => setState(() {
              _searching = !_searching;
              if (!_searching) {
                _search.clear();
                _query = '';
                _allTime = false;
              }
            }),
          ),
        ],
      ),
      body: body,
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.color});

  final String label;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        children: [
          Text(label, style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.outline)),
          const SizedBox(height: 2),
          FittedBox(
            child: AnimatedMoney(value, style: theme.textTheme.titleMedium?.copyWith(color: color, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}
