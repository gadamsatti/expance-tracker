import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../store.dart';
import 'common.dart';

class RecurringPage extends StatelessWidget {
  const RecurringPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final theme = Theme.of(context);
    final list = [...store.recurring]..sort((a, b) {
        if (a.active != b.active) return a.active ? -1 : 1;
        return a.nextDate.compareTo(b.nextDate);
      });
    double monthly(Recurring r) => switch (r.frequency) {
          Frequency.daily => r.amount * 30 / r.every,
          Frequency.weekly => r.amount * 52 / 12 / r.every,
          Frequency.monthly => r.amount / r.every,
          Frequency.yearly => r.amount / 12 / r.every,
        };
    final active = list.where((r) => r.active);
    final out = active.where((r) => r.type == TxnType.expense).fold<double>(0, (s, r) => s + monthly(r));
    final inc = active.where((r) => r.type == TxnType.income).fold<double>(0, (s, r) => s + monthly(r));

    return Scaffold(
      appBar: AppBar(title: const Text('Recurring')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'addRecurring',
        onPressed: () => openRecurringEditor(context),
        icon: const Icon(Icons.add),
        label: const Text('New recurring'),
      ),
      body: list.isEmpty
          ? const EmptyState(
              icon: Icons.event_repeat,
              title: 'No recurring transactions',
              message: 'Add rent, salary, EMIs, subscriptions or SIPs once and they are entered automatically.',
            )
          : ListView(
              padding: const EdgeInsets.only(bottom: 100),
              children: [
                Card(
                  margin: const EdgeInsets.all(16),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(children: [
                            Text('Monthly bills', style: theme.textTheme.labelMedium),
                            Text(money(store, out),
                                style: theme.textTheme.titleLarge?.copyWith(
                                    color: typeColor(TxnType.expense, brightness: theme.brightness),
                                    fontWeight: FontWeight.w700)),
                          ]),
                        ),
                        Expanded(
                          child: Column(children: [
                            Text('Monthly income', style: theme.textTheme.labelMedium),
                            Text(money(store, inc),
                                style: theme.textTheme.titleLarge?.copyWith(
                                    color: typeColor(TxnType.income, brightness: theme.brightness),
                                    fontWeight: FontWeight.w700)),
                          ]),
                        ),
                      ],
                    ),
                  ),
                ),
                for (final r in list) _RecurringTile(r: r),
              ],
            ),
    );
  }
}

class _RecurringTile extends StatelessWidget {
  const _RecurringTile({required this.r});

  final Recurring r;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final theme = Theme.of(context);
    final cat = store.category(r.categoryId);
    final title = r.type == TxnType.transfer
        ? 'Transfer to ${store.account(r.toAccountId)?.name ?? '?'}'
        : (r.note.isNotEmpty ? r.note : cat?.name ?? 'Recurring');
    return Opacity(
      opacity: r.active ? 1 : 0.5,
      child: ListTile(
        onTap: () => openRecurringEditor(context, existing: r),
        leading: r.type == TxnType.transfer
            ? const IconBubble(icon: Icons.swap_horiz, color: transferColor)
            : IconBubble(icon: cat == null ? Icons.category : iconFor(cat.icon), color: Color(cat?.color ?? 0xFF90A4AE)),
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          '${r.frequency.label(r.every)} · ${r.active ? 'next ${dayLabel(r.nextDate)}' : 'paused'}',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(money(store, r.amount),
                style: theme.textTheme.titleSmall?.copyWith(
                    color: typeColor(r.type, brightness: theme.brightness), fontWeight: FontWeight.w700)),
            Switch(
              value: r.active,
              onChanged: (v) {
                r.active = v;
                if (v) {
                  final today = dateOnly(DateTime.now());
                  while (r.nextDate.isBefore(today)) {
                    r.nextDate = r.advance(r.nextDate);
                  }
                }
                store.changed();
              },
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> openRecurringEditor(BuildContext context, {Recurring? existing}) {
  return Navigator.push(
      context, MaterialPageRoute(fullscreenDialog: true, builder: (_) => _RecurringEditor(existing: existing)));
}

class _RecurringEditor extends StatefulWidget {
  const _RecurringEditor({this.existing});

  final Recurring? existing;

  @override
  State<_RecurringEditor> createState() => _RecurringEditorState();
}

class _RecurringEditorState extends State<_RecurringEditor> {
  late final e = widget.existing;
  late TxnType _type = e?.type ?? TxnType.expense;
  late final _amount = TextEditingController(text: e == null ? '' : e!.amount.toStringAsFixed(2).replaceAll('.00', ''));
  late final _note = TextEditingController(text: e?.note);
  late String? _categoryId = e?.categoryId;
  late String? _accountId = e?.accountId ?? StoreScope.read(context).defaultAccount?.id;
  late String? _toAccountId = e?.toAccountId;
  late Frequency _freq = e?.frequency ?? Frequency.monthly;
  late int _every = e?.every ?? 1;
  late DateTime _next = e?.nextDate ?? dateOnly(DateTime.now());
  late DateTime? _end = e?.endDate;
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final messenger = ScaffoldMessenger.of(context);
    String? err;
    if (_accountId == null) err = 'Choose an account';
    if (_type == TxnType.transfer && (_toAccountId == null || _toAccountId == _accountId)) err = 'Choose two different accounts';
    if (_type != TxnType.transfer && _categoryId == null) err = 'Choose a category';
    if (err != null) {
      messenger.showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    final store = StoreScope.read(context);
    final r = e ??
        Recurring(
          id: newId(),
          type: _type,
          amount: 0,
          accountId: _accountId!,
          frequency: _freq,
          startDate: _next,
          nextDate: _next,
        );
    final created = store.txns.where((t) => t.recurringId == r.id).length;
    r
      ..type = _type
      ..amount = double.parse(_amount.text.trim())
      ..accountId = _accountId!
      ..toAccountId = _type == TxnType.transfer ? _toAccountId : null
      ..categoryId = _type == TxnType.transfer ? null : _categoryId
      ..note = _note.text.trim()
      ..frequency = _freq
      ..every = _every
      ..nextDate = dateOnly(_next)
      ..endDate = _end;
    if (e == null || created == 0) r.startDate = dateOnly(_next);
    final before = store.txns.length;
    store.upsertRecurring(r);
    final added = store.txns.length - before;
    Navigator.pop(context);
    if (added > 0) {
      messenger.showSnackBar(SnackBar(content: Text('Added $added past ${added == 1 ? 'entry' : 'entries'} up to today')));
    }
  }

  Future<void> _delete() async {
    final store = StoreScope.read(context);
    final nav = Navigator.of(context);
    if (await confirm(context, 'Delete recurring?',
        'Future entries will stop. Transactions already added stay in your history.')) {
      store.deleteRecurring(e!);
      nav.pop();
    }
  }

  Future<void> _pickAccount(bool to) async {
    final a = await pickAccount(context, excludeId: to ? _accountId : _toAccountId);
    if (a != null) setState(() => to ? _toAccountId = a.id : _accountId = a.id);
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final theme = Theme.of(context);
    final cats = store.categoriesFor(_type == TxnType.income ? TxnType.income : TxnType.expense);
    return Scaffold(
      appBar: AppBar(
        title: Text(e == null ? 'New recurring' : 'Edit recurring'),
        actions: [
          if (e != null) IconButton(icon: const Icon(Icons.delete_outline), onPressed: _delete),
          TextButton(onPressed: _save, child: const Text('Save')),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SegmentedButton<TxnType>(
              segments: const [
                ButtonSegment(value: TxnType.expense, label: Text('Expense')),
                ButtonSegment(value: TxnType.income, label: Text('Income')),
                ButtonSegment(value: TxnType.transfer, label: Text('Transfer')),
              ],
              selected: {_type},
              onSelectionChanged: (s) => setState(() {
                _type = s.first;
                if (store.category(_categoryId)?.type != _type) _categoryId = null;
              }),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: theme.textTheme.headlineSmall,
              decoration: InputDecoration(labelText: 'Amount', prefixText: store.settings.currency),
              validator: (v) {
                final n = double.tryParse(v?.trim() ?? '');
                return n == null || n <= 0 ? 'Enter an amount' : null;
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Name / note', hintText: 'e.g. House rent, Netflix, SIP'),
            ),
            const SizedBox(height: 16),
            if (_type != TxnType.transfer) ...[
              Text('Category', style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final c in cats)
                    ChoiceChip(
                      avatar: Icon(iconFor(c.icon), size: 18, color: Color(c.color)),
                      label: Text(c.name),
                      selected: _categoryId == c.id,
                      onSelected: (_) => setState(() => _categoryId = c.id),
                    ),
                ],
              ),
              const SizedBox(height: 12),
            ],
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.account_balance_wallet_outlined),
              title: Text(_type == TxnType.transfer ? 'From account' : 'Account'),
              subtitle: Text(store.account(_accountId)?.name ?? 'Choose'),
              onTap: () => _pickAccount(false),
            ),
            if (_type == TxnType.transfer)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.call_received),
                title: const Text('To account'),
                subtitle: Text(store.account(_toAccountId)?.name ?? 'Choose'),
                onTap: () => _pickAccount(true),
              ),
            const Divider(),
            Text('Repeats', style: theme.textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                for (final f in Frequency.values)
                  ChoiceChip(label: Text(f.label(1)), selected: _freq == f, onSelected: (_) => setState(() => _freq = f)),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Text('Every'),
                IconButton(
                  onPressed: _every > 1 ? () => setState(() => _every--) : null,
                  icon: const Icon(Icons.remove_circle_outline),
                ),
                Text('$_every', style: theme.textTheme.titleMedium),
                IconButton(onPressed: () => setState(() => _every++), icon: const Icon(Icons.add_circle_outline)),
                Text('${switch (_freq) {
                  Frequency.daily => 'day',
                  Frequency.weekly => 'week',
                  Frequency.monthly => 'month',
                  Frequency.yearly => 'year',
                }}${_every > 1 ? 's' : ''}'),
              ],
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event),
              title: Text(e == null ? 'First date' : 'Next date'),
              subtitle: Text(dayLabel(_next)),
              onTap: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: _next,
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100),
                );
                if (d != null) setState(() => _next = d);
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event_busy),
              title: const Text('Ends'),
              subtitle: Text(_end == null ? 'Never' : dayLabel(_end!)),
              trailing: _end == null ? null : IconButton(icon: const Icon(Icons.clear), onPressed: () => setState(() => _end = null)),
              onTap: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: _end ?? _next.add(const Duration(days: 365)),
                  firstDate: _next,
                  lastDate: DateTime(2100),
                );
                if (d != null) setState(() => _end = d);
              },
            ),
            if (_next.isBefore(dateOnly(DateTime.now())))
              Card(
                color: theme.colorScheme.tertiaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    'The date is in the past, so entries from ${shortDate(_next)} up to today will be added when you save.',
                    style: TextStyle(color: theme.colorScheme.onTertiaryContainer),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
