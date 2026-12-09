import 'dart:io';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../store.dart';

final _moneyFmt = NumberFormat('#,##,##0.##', 'en_IN');
final _moneyCompact = NumberFormat.compact(locale: 'en_IN');

String money(AppStore store, double v, {bool compact = false, bool signed = false}) {
  final sign = v < 0 ? '-' : (signed && v > 0 ? '+' : '');
  final abs = v.abs();
  final body = compact && abs >= 100000 ? _moneyCompact.format(abs) : _moneyFmt.format(abs);
  return '$sign${store.settings.currency}$body';
}

String dayLabel(DateTime d) {
  final today = dateOnly(DateTime.now());
  final day = dateOnly(d);
  final diff = today.difference(day).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  if (diff == -1) return 'Tomorrow';
  if (day.year == today.year) return DateFormat('EEE, d MMM').format(d);
  return DateFormat('EEE, d MMM y').format(d);
}

String shortDate(DateTime d) => DateFormat('d MMM y').format(d);

const incomeColor = Color(0xFF2E7D32);
const expenseColor = Color(0xFFD32F2F);
const transferColor = Color(0xFF1565C0);

Color typeColor(TxnType t, {Brightness brightness = Brightness.light}) {
  final dark = brightness == Brightness.dark;
  return switch (t) {
    TxnType.income => dark ? const Color(0xFF81C784) : incomeColor,
    TxnType.expense => dark ? const Color(0xFFE57373) : expenseColor,
    TxnType.transfer => dark ? const Color(0xFF64B5F6) : transferColor,
  };
}

String typeLabel(TxnType t) => switch (t) {
      TxnType.expense => 'Expense',
      TxnType.income => 'Income',
      TxnType.transfer => 'Transfer',
    };

/// A coloured circle with an icon, used for categories and accounts.
class IconBubble extends StatelessWidget {
  const IconBubble({super.key, required this.icon, required this.color, this.size = 40, this.selected = false});

  final IconData icon;
  final Color color;
  final double size;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: selected ? color : color.withValues(alpha: 0.18),
        shape: BoxShape.circle,
        border: selected ? Border.all(color: color, width: 2) : null,
        boxShadow: selected
            ? [BoxShadow(color: color.withValues(alpha: 0.4), blurRadius: 8, offset: const Offset(0, 3))]
            : null,
      ),
      child: Icon(icon, size: size * 0.52, color: selected ? Colors.white : color),
    );
  }
}

Widget txnIcon(AppStore store, Txn t, {double size = 42}) {
  if (t.type == TxnType.transfer) {
    return IconBubble(icon: Icons.swap_horiz, color: transferColor, size: size);
  }
  final c = store.category(t.categoryId);
  return IconBubble(
    icon: c == null ? Icons.category : iconFor(c.icon),
    color: Color(c?.color ?? 0xFF90A4AE),
    size: size,
  );
}

String txnTitle(AppStore store, Txn t) {
  if (t.type == TxnType.transfer) {
    final to = store.account(t.toAccountId);
    if (to != null && to.type == AccountType.creditCard) return '${to.name} bill payment';
    return 'Transfer';
  }
  return store.category(t.categoryId)?.name ?? 'Uncategorised';
}

class TxnTile extends StatelessWidget {
  const TxnTile({super.key, required this.txn, this.onTap, this.showDate = false});

  final Txn txn;
  final VoidCallback? onTap;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final theme = Theme.of(context);
    final t = txn;
    final from = store.account(t.accountId);
    final to = store.account(t.toAccountId);
    final subtitle = [
      if (t.type == TxnType.transfer) '${from?.name ?? '?'} → ${to?.name ?? '?'}' else from?.name ?? '',
      if (t.note.isNotEmpty) t.note,
      if (showDate) dayLabel(t.date),
    ].join(' · ');
    final sign = switch (t.type) {
      TxnType.expense => '-',
      TxnType.income => '+',
      TxnType.transfer => '',
    };
    return ListTile(
      onTap: onTap,
      leading: txnIcon(store, t),
      title: Text(txnTitle(store, t), maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (t.recurringId != null)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Icon(Icons.repeat, size: 16, color: theme.colorScheme.outline),
            ),
          if (t.photos.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Icon(Icons.photo_camera, size: 16, color: theme.colorScheme.outline),
            ),
          Text(
            '$sign${money(store, t.amount)}',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: typeColor(t.type, brightness: theme.brightness),
            ),
          ),
        ],
      ),
    );
  }
}

/// Removes a transaction with an Undo option. Photo files are deleted only
/// once the undo window has passed.
void deleteTxnWithUndo(BuildContext context, Txn t) {
  final store = StoreScope.read(context);
  store.removeTxn(t);
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger
      .showSnackBar(SnackBar(
        content: Text('${txnTitle(store, t)} deleted'),
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(label: 'Undo', onPressed: () => store.addTxn(t)),
      ))
      .closed
      .then((reason) {
    if (reason != SnackBarClosedReason.action) deletePhotoFiles(t.photos);
  });
}

void deletePhotoFiles(Iterable<String> paths) {
  for (final p in paths) {
    try {
      final f = File(p);
      if (f.existsSync()) f.deleteSync();
    } catch (_) {}
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.message, this.action});

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.6, end: 1),
              duration: const Duration(milliseconds: 600),
              curve: Curves.elasticOut,
              builder: (context, v, child) => Transform.scale(scale: v, child: child),
              child: CircleAvatar(
                radius: 40,
                backgroundColor: theme.colorScheme.primaryContainer,
                child: Icon(icon, size: 40, color: theme.colorScheme.onPrimaryContainer),
              ),
            ),
            const SizedBox(height: 16),
            Text(title, style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(message!,
                  style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.outline),
                  textAlign: TextAlign.center),
            ],
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.action, this.onAction});

  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 8, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          ),
          if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
        ],
      ),
    );
  }
}

/// Animates a number counting up to [value].
class AnimatedMoney extends StatelessWidget {
  const AnimatedMoney(this.value, {super.key, this.style, this.compact = false});

  final double value;
  final TextStyle? style;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: value),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text(money(store, v, compact: compact), style: style),
    );
  }
}

Future<bool> confirm(BuildContext context, String title, String message, {String ok = 'Delete'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(ok)),
      ],
    ),
  );
  return r ?? false;
}

/// Picks a colour from [kColors].
class ColorPickerRow extends StatelessWidget {
  const ColorPickerRow({super.key, required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final c in kColors)
          GestureDetector(
            onTap: () => onChanged(c),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: Color(c),
                shape: BoxShape.circle,
                border: Border.all(
                  color: c == value ? Theme.of(context).colorScheme.onSurface : Colors.transparent,
                  width: 3,
                ),
              ),
              child: c == value ? const Icon(Icons.check, size: 18, color: Colors.white) : null,
            ),
          ),
      ],
    );
  }
}

/// Bottom sheet to choose an account.
Future<Account?> pickAccount(BuildContext context, {String? title, String? excludeId}) {
  final store = StoreScope.read(context);
  return showModalBottomSheet<Account>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(title ?? 'Choose account', style: Theme.of(context).textTheme.titleMedium),
            ),
            for (final a in store.activeAccounts.where((a) => a.id != excludeId))
              ListTile(
                leading: IconBubble(icon: a.type.icon, color: Color(a.color)),
                title: Text(a.name),
                subtitle: Text(a.type.label),
                trailing: Text(money(store, store.balance(a))),
                onTap: () => Navigator.pop(context, a),
              ),
          ],
        ),
      ),
    ),
  );
}
