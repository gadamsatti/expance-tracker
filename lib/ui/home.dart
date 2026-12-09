import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../store.dart';
import 'accounts.dart';
import 'add_txn.dart';
import 'common.dart';
import 'recurring.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.onSeeAll, required this.onSeeAccounts});

  final VoidCallback onSeeAll;
  final VoidCallback onSeeAccounts;

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final theme = Theme.of(context);
    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month);
    final month = store.txnsBetween(monthStart, DateTime(now.year, now.month + 1)).toList();
    final today = store.txnsBetween(dateOnly(now), dateOnly(now).add(const Duration(days: 1))).toList();
    final income = store.total(month, TxnType.income);
    final expense = store.total(month, TxnType.expense);
    final todaySpent = store.total(today, TxnType.expense);
    final recent = store.txns.where((t) => !t.date.isAfter(now)).take(8).toList();
    final upcoming = (store.recurring.where((r) => r.active).toList()
          ..sort((a, b) => a.nextDate.compareTo(b.nextDate)))
        .take(3)
        .toList();
    final quick = store.categoriesByUse(TxnType.expense).take(8).toList();

    return CustomScrollView(
      slivers: [
        SliverAppBar.large(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_greeting()),
              Text(DateFormat('EEEE, d MMMM').format(now),
                  style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.outline)),
            ],
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _SummaryCard(income: income, expense: expense, today: todaySpent),
          ),
        ),
        const SliverToBoxAdapter(child: SectionHeader('Quick add')),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 92,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: quick.length + 1,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                if (i == quick.length) {
                  return _QuickButton(
                    icon: Icons.south_west,
                    color: incomeColor,
                    label: 'Income',
                    onTap: () => openAddTxn(context, type: TxnType.income),
                  );
                }
                final c = quick[i];
                return _QuickButton(
                  icon: iconFor(c.icon),
                  color: Color(c.color),
                  label: c.name,
                  onTap: () => openAddTxn(context, categoryId: c.id),
                );
              },
            ),
          ),
        ),
        if (store.activeAccounts.isNotEmpty) ...[
          SliverToBoxAdapter(child: SectionHeader('Accounts', action: 'Manage', onAction: onSeeAccounts)),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 104,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: store.activeAccounts.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, i) => _AccountChip(account: store.activeAccounts[i]),
              ),
            ),
          ),
        ],
        if (upcoming.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: SectionHeader('Upcoming', action: 'All', onAction: () {
              Navigator.push(context, MaterialPageRoute(builder: (_) => const RecurringPage()));
            }),
          ),
          SliverList.list(
            children: [
              for (final r in upcoming)
                ListTile(
                  dense: true,
                  leading: r.type == TxnType.transfer
                      ? const IconBubble(icon: Icons.swap_horiz, color: transferColor, size: 36)
                      : IconBubble(
                          icon: iconFor(store.category(r.categoryId)?.icon ?? 'other'),
                          color: Color(store.category(r.categoryId)?.color ?? 0xFF90A4AE),
                          size: 36),
                  title: Text(r.note.isNotEmpty ? r.note : store.category(r.categoryId)?.name ?? 'Transfer'),
                  subtitle: Text('${dayLabel(r.nextDate)} · ${r.frequency.label(r.every)}'),
                  trailing: Text(money(store, r.amount),
                      style: TextStyle(
                          fontWeight: FontWeight.w600, color: typeColor(r.type, brightness: theme.brightness))),
                  onTap: () => openRecurringEditor(context, existing: r),
                ),
            ],
          ),
        ],
        SliverToBoxAdapter(child: SectionHeader('Recent', action: recent.isEmpty ? null : 'See all', onAction: onSeeAll)),
        if (recent.isEmpty)
          const SliverToBoxAdapter(
            child: EmptyState(
              icon: Icons.edit_note,
              title: 'Start tracking',
              message: 'Tap a category above or the + button to add your first expense.',
            ),
          )
        else
          SliverList.builder(
            itemCount: recent.length,
            itemBuilder: (context, i) => TxnTile(
              txn: recent[i],
              showDate: true,
              onTap: () => openAddTxn(context, edit: recent[i].copy()),
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 100)),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.income, required this.expense, required this.today});

  final double income;
  final double expense;
  final double today;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const onCard = Colors.white;
    final ratio = income <= 0 ? (expense > 0 ? 1.0 : 0.0) : (expense / income).clamp(0.0, 1.0);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          colors: [scheme.primary, Color.lerp(scheme.primary, scheme.tertiary, 0.7)!],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [BoxShadow(color: scheme.primary.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 8))],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Spent this month', style: theme.textTheme.labelLarge?.copyWith(color: onCard.withValues(alpha: 0.85))),
          const SizedBox(height: 4),
          AnimatedMoney(expense,
              style: theme.textTheme.displaySmall?.copyWith(color: onCard, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: ratio),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: v,
                minHeight: 8,
                color: ratio > 0.9 ? const Color(0xFFFFAB91) : onCard,
                backgroundColor: onCard.withValues(alpha: 0.25),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            income > 0 ? '${(ratio * 100).round()}% of this month\'s income' : 'No income recorded this month',
            style: theme.textTheme.bodySmall?.copyWith(color: onCard.withValues(alpha: 0.85)),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _item(context, Icons.today, 'Today', today),
              _item(context, Icons.south_west, 'Income', income),
              _item(context, Icons.savings_outlined, 'Saved', income - expense),
            ],
          ),
        ],
      ),
    );
  }

  Widget _item(BuildContext context, IconData icon, String label, double v) {
    final theme = Theme.of(context);
    return Expanded(
      child: Row(
        children: [
          Icon(icon, size: 18, color: Colors.white70),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.labelSmall?.copyWith(color: Colors.white70)),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: AnimatedMoney(v, compact: true,
                      style: theme.textTheme.titleSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickButton extends StatefulWidget {
  const _QuickButton({required this.icon, required this.color, required this.label, required this.onTap});

  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;

  @override
  State<_QuickButton> createState() => _QuickButtonState();
}

class _QuickButtonState extends State<_QuickButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? 0.88 : 1,
        duration: const Duration(milliseconds: 120),
        child: SizedBox(
          width: 68,
          child: Column(
            children: [
              IconBubble(icon: widget.icon, color: widget.color, size: 52),
              const SizedBox(height: 6),
              Text(widget.label,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, height: 1.1)),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccountChip extends StatelessWidget {
  const _AccountChip({required this.account});

  final Account account;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final theme = Theme.of(context);
    final color = Color(account.color);
    final bal = store.balance(account);
    return SizedBox(
      width: 160,
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.push(
              context, MaterialPageRoute(builder: (_) => AccountDetailPage(accountId: account.id))),
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [color.withValues(alpha: 0.3), color.withValues(alpha: 0.05)]),
            ),
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(account.type.icon, size: 18, color: color),
                    const SizedBox(width: 6),
                    Expanded(child: Text(account.name, maxLines: 1, overflow: TextOverflow.ellipsis)),
                  ],
                ),
                const Spacer(),
                Text(account.type.isLiability ? 'Outstanding' : 'Balance',
                    style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.outline)),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: AnimatedMoney(bal, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
