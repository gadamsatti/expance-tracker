import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../store.dart';
import 'add_txn.dart';
import 'common.dart';
import 'transactions.dart';

class AccountsPage extends StatelessWidget {
  const AccountsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final theme = Theme.of(context);
    final active = store.activeAccounts;
    final assets = active.where((a) => !a.type.isLiability).toList();
    final liabilities = active.where((a) => a.type.isLiability).toList();
    final archived = store.accounts.where((a) => a.archived).toList();
    final totalAssets = assets.fold<double>(0, (s, a) => s + store.balance(a));
    final totalOwed = liabilities.fold<double>(0, (s, a) => s + store.balance(a));

    return Scaffold(
      appBar: AppBar(title: const Text('Accounts')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'addAccount',
        onPressed: () => openAccountEditor(context),
        icon: const Icon(Icons.add),
        label: const Text('Add account'),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 100),
        children: [
          Card(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            color: theme.colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Net worth', style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.onPrimaryContainer)),
                  AnimatedMoney(store.netWorth,
                      style: theme.textTheme.headlineMedium
                          ?.copyWith(fontWeight: FontWeight.w800, color: theme.colorScheme.onPrimaryContainer)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: _miniStat(context, 'You have', totalAssets, incomeColor)),
                      Expanded(child: _miniStat(context, 'You owe', totalOwed, expenseColor)),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (active.isEmpty)
            const EmptyState(
              icon: Icons.account_balance,
              title: 'No accounts yet',
              message: 'Add your bank accounts, cash, wallets and credit cards.',
            ),
          if (assets.isNotEmpty) const SectionHeader('Bank, cash & wallets'),
          for (final a in assets) AccountCard(account: a),
          if (liabilities.isNotEmpty) const SectionHeader('Credit cards & loans'),
          for (final a in liabilities) AccountCard(account: a),
          if (archived.isNotEmpty)
            ExpansionTile(
              title: Text('Archived (${archived.length})'),
              children: [for (final a in archived) AccountCard(account: a)],
            ),
        ],
      ),
    );
  }

  Widget _miniStat(BuildContext context, String label, double v, Color color) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onPrimaryContainer)),
        AnimatedMoney(v, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: theme.colorScheme.onPrimaryContainer)),
      ],
    );
  }
}

class AccountCard extends StatelessWidget {
  const AccountCard({super.key, required this.account, this.compact = false});

  final Account account;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final theme = Theme.of(context);
    final a = account;
    final bal = store.balance(a);
    final color = Color(a.color);
    final isCard = a.type == AccountType.creditCard;
    final used = isCard && a.creditLimit > 0 ? (bal / a.creditLimit).clamp(0.0, 1.0) : 0.0;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AccountDetailPage(accountId: a.id))),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [color.withValues(alpha: 0.22), color.withValues(alpha: 0.04)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconBubble(icon: a.type.icon, color: color),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(a.name, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                        Text(
                          [
                            a.type.label,
                            if (store.settings.defaultAccountId == a.id) 'Default',
                          ].join(' · '),
                          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (a.type.isLiability)
                        Text(bal > 0 ? 'Outstanding' : 'Nothing due', style: theme.textTheme.labelSmall),
                      AnimatedMoney(
                        bal,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: a.type.isLiability
                              ? (bal > 0 ? typeColor(TxnType.expense, brightness: theme.brightness) : null)
                              : (bal < 0 ? typeColor(TxnType.expense, brightness: theme.brightness) : null),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              if (isCard && a.creditLimit > 0) ...[
                const SizedBox(height: 12),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: used),
                  duration: const Duration(milliseconds: 800),
                  curve: Curves.easeOutCubic,
                  builder: (context, v, _) => ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: v,
                      minHeight: 8,
                      color: used > 0.8 ? expenseColor : color,
                      backgroundColor: color.withValues(alpha: 0.15),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Text('Available ${money(store, a.creditLimit - bal)}', style: theme.textTheme.bodySmall),
                    const Spacer(),
                    Text('Limit ${money(store, a.creditLimit)}', style: theme.textTheme.bodySmall),
                  ],
                ),
                if (a.dueDay != null || a.billingDay != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      [
                        if (a.billingDay != null) 'Bill on ${_ordinal(a.billingDay!)}',
                        if (a.dueDay != null) 'due ${_ordinal(a.dueDay!)}',
                      ].join(', '),
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

String _ordinal(int d) {
  if (d >= 11 && d <= 13) return '${d}th';
  return switch (d % 10) { 1 => '${d}st', 2 => '${d}nd', 3 => '${d}rd', _ => '${d}th' };
}

class AccountDetailPage extends StatelessWidget {
  const AccountDetailPage({super.key, required this.accountId});

  final String accountId;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final a = store.account(accountId);
    if (a == null) return const Scaffold(body: SizedBox.shrink());
    final bal = store.balance(a);
    return Scaffold(
      appBar: AppBar(
        title: Text(a.name),
        actions: [
          IconButton(icon: const Icon(Icons.edit_outlined), tooltip: 'Edit', onPressed: () => openAccountEditor(context, existing: a)),
        ],
      ),
      floatingActionButton: a.type.isLiability && bal > 0
          ? FloatingActionButton.extended(
              heroTag: 'pay',
              icon: const Icon(Icons.payments),
              label: const Text('Pay bill'),
              onPressed: () => openAddTxn(
                context,
                type: TxnType.transfer,
                accountId: store.activeAccounts.where((x) => !x.type.isLiability).firstOrNull?.id,
                toAccountId: a.id,
                amount: bal,
              ),
            )
          : FloatingActionButton(
              heroTag: 'addHere',
              onPressed: () => openAddTxn(context, accountId: a.id),
              child: const Icon(Icons.add),
            ),
      body: Column(
        children: [
          AccountCard(account: a),
          Expanded(child: TransactionsView(accountId: a.id, embedded: true)),
        ],
      ),
    );
  }
}

Future<void> openAccountEditor(BuildContext context, {Account? existing}) {
  return Navigator.push(context, MaterialPageRoute(fullscreenDialog: true, builder: (_) => _AccountEditor(existing: existing)));
}

class _AccountEditor extends StatefulWidget {
  const _AccountEditor({this.existing});

  final Account? existing;

  @override
  State<_AccountEditor> createState() => _AccountEditorState();
}

class _AccountEditorState extends State<_AccountEditor> {
  late final e = widget.existing;
  late final _name = TextEditingController(text: e?.name);
  late final _opening = TextEditingController(text: e == null || e!.openingBalance == 0 ? '' : _num(e!.openingBalance));
  late final _limit = TextEditingController(text: e == null || e!.creditLimit == 0 ? '' : _num(e!.creditLimit));
  late final _note = TextEditingController(text: e?.note);
  late AccountType _type = e?.type ?? AccountType.bank;
  late int _color = e?.color ?? kColors[5];
  late int? _billingDay = e?.billingDay;
  late int? _dueDay = e?.dueDay;
  late bool _default = e != null && StoreScope.read(context).settings.defaultAccountId == e!.id;
  final _formKey = GlobalKey<FormState>();

  static String _num(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  @override
  void dispose() {
    _name.dispose();
    _opening.dispose();
    _limit.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final store = StoreScope.read(context);
    final a = e ?? Account(id: newId(), name: '', type: _type);
    a
      ..name = _name.text.trim()
      ..type = _type
      ..openingBalance = double.tryParse(_opening.text.trim()) ?? 0
      ..creditLimit = _type == AccountType.creditCard ? double.tryParse(_limit.text.trim()) ?? 0 : 0
      ..billingDay = _type == AccountType.creditCard ? _billingDay : null
      ..dueDay = _type.isLiability ? _dueDay : null
      ..color = _color
      ..note = _note.text.trim();
    if (_default) store.settings.defaultAccountId = a.id;
    store.upsertAccount(a);
    Navigator.pop(context);
  }

  Future<void> _delete() async {
    final store = StoreScope.read(context);
    final nav = Navigator.of(context);
    final a = e!;
    if (store.accountInUse(a)) {
      final ok = await confirm(context, a.archived ? 'Restore account?' : 'Archive account?',
          a.archived
              ? 'Show "${a.name}" again in your accounts.'
              : '"${a.name}" has transactions, so it will be archived (hidden) instead of deleted. History is kept.',
          ok: a.archived ? 'Restore' : 'Archive');
      if (!ok) return;
      a.archived = !a.archived;
      if (a.archived && store.settings.defaultAccountId == a.id) {
        store.settings.defaultAccountId = store.activeAccounts.where((x) => x.id != a.id).firstOrNull?.id;
      }
      store.changed();
      nav.popUntil((r) => r.isFirst);
      return;
    }
    if (await confirm(context, 'Delete account?', 'Delete "${a.name}"? This cannot be undone.')) {
      store.deleteAccount(a);
      nav.popUntil((r) => r.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isCard = _type == AccountType.creditCard;
    final store = StoreScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(e == null ? 'New account' : 'Edit account'),
        actions: [
          if (e != null)
            IconButton(
              icon: Icon(e!.archived ? Icons.unarchive_outlined : Icons.delete_outline),
              tooltip: e!.archived ? 'Restore' : 'Delete',
              onPressed: _delete,
            ),
          TextButton(onPressed: _save, child: const Text('Save')),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Type', style: theme.textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in AccountType.values)
                  ChoiceChip(
                    avatar: Icon(t.icon, size: 18),
                    label: Text(t.label),
                    selected: _type == t,
                    onSelected: (_) {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _type = t;
                        if (_name.text.isEmpty || AccountType.values.any((x) => x.label == _name.text)) {
                          _name.text = t.label;
                        }
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: 'Name',
                hintText: isCard ? 'e.g. HDFC Millennia' : 'e.g. SBI Savings',
                prefixIcon: Icon(_type.icon, color: Color(_color)),
              ),
              validator: (v) => v == null || v.trim().isEmpty ? 'Enter a name' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _opening,
              keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
              decoration: InputDecoration(
                labelText: _type.isLiability ? 'Amount owed now' : 'Current balance',
                helperText: e == null ? null : 'Balance before any transactions recorded in the app',
                prefixText: store.settings.currency,
              ),
              validator: (v) => v != null && v.trim().isNotEmpty && double.tryParse(v.trim()) == null ? 'Enter a number' : null,
            ),
            if (isCard) ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: _limit,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: 'Credit limit', prefixText: store.settings.currency),
                validator: (v) => v != null && v.trim().isNotEmpty && double.tryParse(v.trim()) == null ? 'Enter a number' : null,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _dayPicker('Statement day', _billingDay, (d) => setState(() => _billingDay = d))),
                  const SizedBox(width: 12),
                  Expanded(child: _dayPicker('Due day', _dueDay, (d) => setState(() => _dueDay = d))),
                ],
              ),
            ] else if (_type == AccountType.loan) ...[
              const SizedBox(height: 12),
              _dayPicker('EMI day', _dueDay, (d) => setState(() => _dueDay = d)),
            ],
            const SizedBox(height: 20),
            Text('Colour', style: theme.textTheme.labelLarge),
            const SizedBox(height: 8),
            ColorPickerRow(value: _color, onChanged: (c) => setState(() => _color = c)),
            const SizedBox(height: 12),
            TextField(controller: _note, decoration: const InputDecoration(labelText: 'Note (optional)')),
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Default account for new entries'),
              value: _default,
              onChanged: (v) => setState(() => _default = v),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dayPicker(String label, int? value, ValueChanged<int?> onChanged) {
    return DropdownButtonFormField<int?>(
      initialValue: value,
      decoration: InputDecoration(labelText: label),
      items: [
        const DropdownMenuItem(value: null, child: Text('—')),
        for (var d = 1; d <= 31; d++) DropdownMenuItem(value: d, child: Text('$d')),
      ],
      onChanged: onChanged,
    );
  }
}
