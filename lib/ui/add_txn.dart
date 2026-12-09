import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../store.dart';
import 'categories.dart';
import 'common.dart';
import 'photos.dart';

/// Opens the add/edit transaction screen. Returns true when something was saved.
Future<bool?> openAddTxn(
  BuildContext context, {
  Txn? edit,
  TxnType type = TxnType.expense,
  String? categoryId,
  String? accountId,
  String? toAccountId,
  double? amount,
}) {
  return Navigator.of(context).push<bool>(PageRouteBuilder(
    transitionDuration: const Duration(milliseconds: 350),
    reverseTransitionDuration: const Duration(milliseconds: 250),
    pageBuilder: (_, _, _) => AddTxnPage(
      edit: edit,
      initialType: type,
      initialCategoryId: categoryId,
      initialAccountId: accountId,
      initialToAccountId: toAccountId,
      initialAmount: amount,
    ),
    transitionsBuilder: (_, anim, _, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      return SlideTransition(
        position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(curved),
        child: child,
      );
    },
  ));
}

class AddTxnPage extends StatefulWidget {
  const AddTxnPage({
    super.key,
    this.edit,
    this.initialType = TxnType.expense,
    this.initialCategoryId,
    this.initialAccountId,
    this.initialToAccountId,
    this.initialAmount,
  });

  final Txn? edit;
  final TxnType initialType;
  final String? initialCategoryId;
  final String? initialAccountId;
  final String? initialToAccountId;
  final double? initialAmount;

  @override
  State<AddTxnPage> createState() => _AddTxnPageState();
}

enum _Repeat { none, daily, weekly, monthly, yearly }

class _AddTxnPageState extends State<AddTxnPage> {
  late TxnType _type;
  String _expr = '';
  String? _categoryId;
  String? _accountId;
  String? _toAccountId;
  late DateTime _date;
  final _note = TextEditingController();
  final _noteFocus = FocusNode();
  List<String> _photos = [];
  final List<String> _addedPhotos = [];
  final List<String> _removedPhotos = [];
  _Repeat _repeat = _Repeat.none;
  bool _saved = false;
  int _shake = 0;

  bool get _editing => widget.edit != null;

  @override
  void initState() {
    super.initState();
    final store = StoreScope.read(context);
    final e = widget.edit;
    _type = e?.type ?? widget.initialType;
    final amt = e?.amount ?? widget.initialAmount;
    if (amt != null && amt > 0) _expr = _fmtNum(amt);
    _categoryId = e?.categoryId ?? widget.initialCategoryId;
    _accountId = e?.accountId ?? widget.initialAccountId ?? store.defaultAccount?.id;
    _toAccountId = e?.toAccountId ?? widget.initialToAccountId;
    _date = e?.date ?? DateTime.now();
    _note.text = e?.note ?? '';
    _photos = [...?e?.photos];
    _noteFocus.addListener(() => setState(() {}));
    if (_type == TxnType.transfer && _toAccountId == null) {
      _toAccountId = store.activeAccounts.where((a) => a.id != _accountId).firstOrNull?.id;
    }
  }

  @override
  void dispose() {
    if (!_saved) deletePhotoFiles(_addedPhotos);
    _note.dispose();
    _noteFocus.dispose();
    super.dispose();
  }

  static String _fmtNum(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '');

  double? get _amount => evaluate(_expr);

  bool get _hasOperator => RegExp(r'[+\-×÷]').hasMatch(_expr.length > 1 ? _expr.substring(1) : '');

  void _press(String k) {
    HapticFeedback.selectionClick();
    setState(() {
      const ops = '+-×÷';
      if (k == '⌫') {
        if (_expr.isNotEmpty) _expr = _expr.substring(0, _expr.length - 1);
      } else if (k == 'C') {
        _expr = '';
      } else if (k == '=') {
        final v = _amount;
        if (v != null) _expr = _fmtNum(v);
      } else if (ops.contains(k)) {
        if (_expr.isEmpty) return;
        if (ops.contains(_expr[_expr.length - 1])) {
          _expr = _expr.substring(0, _expr.length - 1) + k;
        } else {
          _expr += k;
        }
      } else if (k == '.') {
        final last = _expr.split(RegExp(r'[+\-×÷]')).last;
        if (last.contains('.')) return;
        _expr += last.isEmpty ? '0.' : '.';
      } else {
        final last = _expr.split(RegExp(r'[+\-×÷]')).last;
        if (last.contains('.') && last.split('.').last.length >= 2) return;
        if (last.replaceAll('.', '').length >= 10) return;
        if (last == '0') _expr = _expr.substring(0, _expr.length - 1);
        _expr += k;
      }
    });
  }

  Future<void> _addPhoto(ImageSource source) async {
    final path = await capturePhoto(context, source);
    if (path != null && mounted) {
      setState(() {
        _photos.add(path);
        _addedPhotos.add(path);
      });
    }
  }

  void _removePhoto(String path) {
    setState(() {
      _photos.remove(path);
      if (_addedPhotos.remove(path)) {
        deletePhotoFiles([path]);
      } else {
        _removedPhotos.add(path);
      }
    });
  }

  String? _validate() {
    final amt = _amount;
    if (amt == null || amt <= 0) return 'Enter an amount';
    if (_accountId == null) return 'Add an account first';
    if (_type == TxnType.transfer) {
      if (_toAccountId == null) return 'Choose where the money goes';
      if (_toAccountId == _accountId) return 'Choose two different accounts';
    } else if (_categoryId == null) {
      return 'Pick a category';
    }
    return null;
  }

  void _save({bool another = false}) {
    final error = _validate();
    if (error != null) {
      HapticFeedback.heavyImpact();
      setState(() => _shake++);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error), behavior: SnackBarBehavior.floating, duration: const Duration(seconds: 2)));
      return;
    }
    HapticFeedback.mediumImpact();
    final store = StoreScope.read(context);
    final t = Txn(
      id: widget.edit?.id ?? newId(),
      type: _type,
      amount: (_amount! * 100).roundToDouble() / 100,
      accountId: _accountId!,
      toAccountId: _type == TxnType.transfer ? _toAccountId : null,
      categoryId: _type == TxnType.transfer ? null : _categoryId,
      date: _date,
      note: _note.text.trim(),
      photos: _photos,
      recurringId: widget.edit?.recurringId,
    );
    if (_editing) {
      store.updateTxn(t);
      deletePhotoFiles(_removedPhotos);
    } else {
      if (_repeat != _Repeat.none) {
        final r = Recurring(
          id: newId(),
          type: t.type,
          amount: t.amount,
          accountId: t.accountId,
          toAccountId: t.toAccountId,
          categoryId: t.categoryId,
          note: t.note,
          frequency: Frequency.values.byName(_repeat.name),
          startDate: dateOnly(_date),
          nextDate: dateOnly(_date),
        );
        r.nextDate = r.advance(r.nextDate);
        t.recurringId = r.id;
        store.addTxn(t);
        store.upsertRecurring(r);
      } else {
        store.addTxn(t);
      }
    }
    _saved = true;
    if (another) {
      final messenger = ScaffoldMessenger.of(context);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text('Saved ${money(store, t.amount)} · ${txnTitle(store, t)}'),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ));
      setState(() {
        _saved = false;
        _addedPhotos.clear();
        _photos = [];
        _expr = '';
        _note.clear();
        _repeat = _Repeat.none;
      });
    } else {
      Navigator.pop(context, true);
    }
  }

  void _delete() {
    final t = widget.edit!;
    // Show the undo snackbar from the navigator, which outlives this page.
    final navContext = Navigator.of(context).context;
    _saved = true;
    Navigator.pop(context, true);
    deleteTxnWithUndo(navContext, t);
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
    );
    if (d == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_date));
    setState(() {
      final t = time ?? TimeOfDay.fromDateTime(_date);
      _date = DateTime(d.year, d.month, d.day, t.hour, t.minute);
    });
  }

  void _setDay(int daysAgo) {
    final now = DateTime.now();
    setState(() => _date = DateTime(now.year, now.month, now.day - daysAgo, now.hour, now.minute));
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final theme = Theme.of(context);
    final color = typeColor(_type, brightness: theme.brightness);
    final showKeypad = !_noteFocus.hasFocus;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
        title: Text(_editing ? 'Edit transaction' : 'Add transaction'),
        actions: [
          if (_editing)
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
          if (!_editing)
            TextButton(onPressed: () => _save(another: true), child: const Text('Save & new')),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 16),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: SegmentedButton<TxnType>(
                    segments: const [
                      ButtonSegment(value: TxnType.expense, label: Text('Expense'), icon: Icon(Icons.arrow_upward)),
                      ButtonSegment(value: TxnType.income, label: Text('Income'), icon: Icon(Icons.arrow_downward)),
                      ButtonSegment(value: TxnType.transfer, label: Text('Transfer'), icon: Icon(Icons.swap_horiz)),
                    ],
                    selected: {_type},
                    showSelectedIcon: false,
                    style: SegmentedButton.styleFrom(
                      selectedBackgroundColor: color.withValues(alpha: 0.15),
                      selectedForegroundColor: color,
                    ),
                    onSelectionChanged: (s) {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _type = s.first;
                        final cat = store.category(_categoryId);
                        if (cat != null && cat.type != _type) _categoryId = null;
                        if (_type == TxnType.transfer && _toAccountId == null) {
                          _toAccountId = store.activeAccounts.where((a) => a.id != _accountId).firstOrNull?.id;
                        }
                      });
                    },
                  ),
                ),
                _AmountDisplay(expr: _expr, color: color, currency: store.settings.currency, shake: _shake,
                    result: _hasOperator ? _amount : null),
                if (_type == TxnType.transfer)
                  _transferPickers(store)
                else
                  _CategoryGrid(
                    type: _type,
                    selectedId: _categoryId,
                    onSelected: (id) {
                      HapticFeedback.selectionClick();
                      setState(() => _categoryId = id);
                    },
                  ),
                const SizedBox(height: 8),
                if (_type != TxnType.transfer)
                  _row(
                    icon: Icons.account_balance_wallet_outlined,
                    label: 'Account',
                    child: _accountChip(store, _accountId, (id) => setState(() => _accountId = id)),
                  ),
                _row(
                  icon: Icons.event,
                  label: 'Date',
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _dayChip('Today', 0),
                        const SizedBox(width: 6),
                        _dayChip('Yesterday', 1),
                        const SizedBox(width: 6),
                        ActionChip(
                          avatar: const Icon(Icons.calendar_month, size: 18),
                          label: Text(_isToday(0) || _isToday(1)
                              ? 'Pick'
                              : '${dayLabel(_date)}, ${TimeOfDay.fromDateTime(_date).format(context)}'),
                          onPressed: _pickDate,
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: TextField(
                    key: const Key('noteField'),
                    controller: _note,
                    focusNode: _noteFocus,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      hintText: 'Add a note (e.g. lunch with team)',
                      prefixIcon: const Icon(Icons.notes),
                      filled: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                    ),
                    onSubmitted: (_) => _noteFocus.unfocus(),
                  ),
                ),
                FutureBuilder(
                  future: store.storage.attachmentsDir(),
                  builder: (context, snap) {
                    if (snap.data == null) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(top: 4, bottom: 8),
                      child: PhotoStrip(photos: _photos, onAdd: _addPhoto, onRemove: _removePhoto),
                    );
                  },
                ),
                if (!_editing)
                  _row(
                    icon: Icons.repeat,
                    label: 'Repeat',
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final r in _Repeat.values)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text(r == _Repeat.none
                                    ? 'Once'
                                    : r.name[0].toUpperCase() + r.name.substring(1)),
                                selected: _repeat == r,
                                onSelected: (_) => setState(() => _repeat = r),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            child: showKeypad
                ? _Keypad(onKey: _press, onSave: () => _save(), color: color, saveLabel: _editing ? 'Update' : 'Save')
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }

  bool _isToday(int daysAgo) {
    final d = dateOnly(DateTime.now().subtract(Duration(days: daysAgo)));
    return dateOnly(_date) == d;
  }

  Widget _dayChip(String label, int daysAgo) => ChoiceChip(
        label: Text(label),
        selected: _isToday(daysAgo),
        onSelected: (_) => _setDay(daysAgo),
      );

  Widget _row({required IconData icon, required String label, required Widget child}) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 2),
      child: Row(
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.outline),
          const SizedBox(width: 8),
          SizedBox(width: 64, child: Text(label, style: theme.textTheme.labelLarge)),
          Expanded(child: child),
        ],
      ),
    );
  }

  Widget _accountChip(AppStore store, String? id, ValueChanged<String> onPick, {String? exclude, String? title}) {
    final a = store.account(id);
    return Align(
      alignment: Alignment.centerLeft,
      child: ActionChip(
        avatar: a == null ? const Icon(Icons.add, size: 18) : Icon(a.type.icon, size: 18, color: Color(a.color)),
        label: Text(a?.name ?? 'Choose'),
        onPressed: () async {
          final picked = await pickAccount(context, excludeId: exclude, title: title);
          if (picked != null) onPick(picked.id);
        },
      ),
    );
  }

  Widget _transferPickers(AppStore store) {
    final theme = Theme.of(context);
    Widget card(String label, String? id, ValueChanged<String> onPick, String? exclude) {
      final a = store.account(id);
      return Expanded(
        child: Card(
          margin: EdgeInsets.zero,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () async {
              final picked = await pickAccount(context, excludeId: exclude, title: label);
              if (picked != null) setState(() => onPick(picked.id));
            },
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Text(label, style: theme.textTheme.labelMedium),
                  const SizedBox(height: 8),
                  IconBubble(
                    icon: a?.type.icon ?? Icons.add,
                    color: Color(a?.color ?? 0xFF90A4AE),
                  ),
                  const SizedBox(height: 6),
                  Text(a?.name ?? 'Choose', maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (a != null)
                    Text(money(store, store.balance(a)),
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline)),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          card('From', _accountId, (id) => _accountId = id, _toAccountId),
          IconButton(
            tooltip: 'Swap',
            icon: const Icon(Icons.swap_horiz),
            onPressed: () => setState(() {
              final t = _accountId;
              _accountId = _toAccountId;
              _toAccountId = t;
            }),
          ),
          card('To', _toAccountId, (id) => _toAccountId = id, _accountId),
        ],
      ),
    );
  }
}

/// Evaluates a simple calculator expression like "120+45×2".
double? evaluate(String expr) {
  if (expr.isEmpty) return null;
  var e = expr;
  while (e.isNotEmpty && '+-×÷.'.contains(e[e.length - 1])) {
    e = e.substring(0, e.length - 1);
  }
  if (e.isEmpty) return null;
  final tokens = RegExp(r'(\d+\.?\d*|[+\-×÷])').allMatches(e).map((m) => m.group(0)!).toList();
  final terms = <double>[];
  final ops = <String>[];
  double? current;
  String? pending;
  for (final tok in tokens) {
    final n = double.tryParse(tok);
    if (n != null) {
      if (current == null) {
        current = n;
      } else if (pending == '×') {
        current *= n;
      } else if (pending == '÷') {
        if (n == 0) return null;
        current /= n;
      }
      pending = null;
    } else if (tok == '×' || tok == '÷') {
      pending = tok;
    } else {
      if (current != null) terms.add(current);
      ops.add(tok);
      current = null;
    }
  }
  if (current != null) terms.add(current);
  if (terms.isEmpty) return null;
  var result = terms.first;
  for (var i = 1; i < terms.length && i - 1 < ops.length; i++) {
    result = ops[i - 1] == '+' ? result + terms[i] : result - terms[i];
  }
  return result;
}

class _AmountDisplay extends StatelessWidget {
  const _AmountDisplay({
    required this.expr,
    required this.color,
    required this.currency,
    required this.shake,
    this.result,
  });

  final String expr;
  final Color color;
  final String currency;
  final int shake;
  final double? result;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return TweenAnimationBuilder<double>(
      key: ValueKey(shake),
      tween: Tween(begin: shake == 0 ? 1 : 0, end: 1),
      duration: const Duration(milliseconds: 400),
      builder: (context, v, child) {
        final dx = shake == 0 ? 0.0 : (1 - v) * 12 * ((v * 20).floor().isEven ? 1 : -1);
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(currency, style: theme.textTheme.headlineMedium?.copyWith(color: color)),
                  const SizedBox(width: 4),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 120),
                    transitionBuilder: (child, anim) => ScaleTransition(scale: Tween(begin: 0.9, end: 1.0).animate(anim), child: child),
                    child: Text(
                      expr.isEmpty ? '0' : expr,
                      key: ValueKey(expr),
                      style: theme.textTheme.displayMedium?.copyWith(
                        color: expr.isEmpty ? color.withValues(alpha: 0.4) : color,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            AnimatedOpacity(
              opacity: result != null ? 1 : 0,
              duration: const Duration(milliseconds: 150),
              child: Text(
                result == null ? ' ' : '= $currency${result!.toStringAsFixed(2)}',
                style: theme.textTheme.titleMedium?.copyWith(color: theme.colorScheme.outline),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryGrid extends StatelessWidget {
  const _CategoryGrid({required this.type, required this.selectedId, required this.onSelected});

  final TxnType type;
  final String? selectedId;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final cats = store.categoriesByUse(type);
    final theme = Theme.of(context);
    return SizedBox(
      height: 196,
      child: GridView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisExtent: 76,
          mainAxisSpacing: 4,
          crossAxisSpacing: 4,
        ),
        itemCount: cats.length + 1,
        itemBuilder: (context, i) {
          if (i == cats.length) {
            return _cell(
              context,
              icon: Icons.add,
              color: theme.colorScheme.outline,
              label: 'New',
              selected: false,
              onTap: () async {
                final c = await editCategory(context, type: type);
                if (c != null) onSelected(c.id);
              },
            );
          }
          final c = cats[i];
          return _cell(
            context,
            key: Key('cat_${c.name}'),
            icon: iconFor(c.icon),
            color: Color(c.color),
            label: c.name,
            selected: c.id == selectedId,
            onTap: () => onSelected(c.id),
          );
        },
      ),
    );
  }

  Widget _cell(BuildContext context,
      {Key? key,
      required IconData icon,
      required Color color,
      required String label,
      required bool selected,
      required VoidCallback onTap}) {
    return InkWell(
      key: key,
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: [
            AnimatedScale(
              scale: selected ? 1.12 : 1,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutBack,
              child: IconBubble(icon: icon, color: color, size: 46, selected: selected),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                height: 1.1,
                fontWeight: selected ? FontWeight.w700 : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Keypad extends StatelessWidget {
  const _Keypad({required this.onKey, required this.onSave, required this.color, required this.saveLabel});

  final ValueChanged<String> onKey;
  final VoidCallback onSave;
  final Color color;
  final String saveLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const rows = [
      ['7', '8', '9', '÷'],
      ['4', '5', '6', '×'],
      ['1', '2', '3', '-'],
      ['.', '0', '⌫', '+'],
    ];
    return Material(
      color: scheme.surfaceContainer,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final row in rows)
                Row(
                  children: [
                    for (final k in row)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(3),
                          child: _Key(
                            label: k,
                            isOp: '÷×-+'.contains(k),
                            onTap: () => onKey(k),
                            onLongPress: k == '⌫' ? () => onKey('C') : null,
                          ),
                        ),
                      ),
                  ],
                ),
              const SizedBox(height: 4),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton.icon(
                  key: const Key('saveButton'),
                  style: FilledButton.styleFrom(
                    backgroundColor: color,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  onPressed: onSave,
                  icon: const Icon(Icons.check),
                  label: Text(saveLabel, style: const TextStyle(fontSize: 17)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.label, required this.onTap, this.isOp = false, this.onLongPress});

  final String label;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool isOp;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: isOp ? scheme.secondaryContainer : scheme.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: Key('key_$label'),
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        onLongPress: onLongPress,
        child: SizedBox(
          height: 50,
          child: Center(
            child: label == '⌫'
                ? Icon(Icons.backspace_outlined, color: scheme.onSurface)
                : Text(
                    label,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w500,
                      color: isOp ? scheme.onSecondaryContainer : scheme.onSurface,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
