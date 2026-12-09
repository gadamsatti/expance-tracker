import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../store.dart';
import 'common.dart';
import 'transactions.dart';

class StatsPage extends StatefulWidget {
  const StatsPage({super.key});

  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  TxnType _type = TxnType.expense;
  int _touched = -1;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final theme = Theme.of(context);
    final next = DateTime(_month.year, _month.month + 1);
    final monthTxns = store.txnsBetween(_month, next).toList();
    final byCat = <String?, double>{};
    for (final t in monthTxns.where((t) => t.type == _type)) {
      byCat[t.categoryId] = (byCat[t.categoryId] ?? 0) + t.amount;
    }
    final entries = byCat.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final total = entries.fold<double>(0, (s, e) => s + e.value);
    final income = store.total(monthTxns, TxnType.income);
    final expense = store.total(monthTxns, TxnType.expense);
    final now = DateTime.now();
    final isCurrent = _month.year == now.year && _month.month == now.month;
    final daysElapsed = isCurrent ? now.day : DateTime(_month.year, _month.month + 1, 0).day;

    return Scaffold(
      appBar: AppBar(title: const Text('Insights')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 100),
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => setState(() {
                  _month = DateTime(_month.year, _month.month - 1);
                  _touched = -1;
                }),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(DateFormat('MMMM y').format(_month),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              ),
              IconButton(
                onPressed: isCurrent
                    ? null
                    : () => setState(() {
                          _month = DateTime(_month.year, _month.month + 1);
                          _touched = -1;
                        }),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                _tile(context, 'Income', income, typeColor(TxnType.income, brightness: theme.brightness)),
                const SizedBox(width: 8),
                _tile(context, 'Expense', expense, typeColor(TxnType.expense, brightness: theme.brightness)),
                const SizedBox(width: 8),
                _tile(context, 'Daily avg', daysElapsed == 0 ? 0 : expense / daysElapsed, theme.colorScheme.primary),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: SegmentedButton<TxnType>(
              segments: const [
                ButtonSegment(value: TxnType.expense, label: Text('Spending')),
                ButtonSegment(value: TxnType.income, label: Text('Income')),
              ],
              selected: {_type},
              onSelectionChanged: (s) => setState(() {
                _type = s.first;
                _touched = -1;
              }),
            ),
          ),
          const SizedBox(height: 8),
          if (entries.isEmpty)
            EmptyState(
              icon: Icons.pie_chart_outline,
              title: 'No ${_type == TxnType.expense ? 'spending' : 'income'} this month',
            )
          else ...[
            SizedBox(
              height: 240,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  PieChart(
                    PieChartData(
                      sectionsSpace: 2,
                      centerSpaceRadius: 70,
                      pieTouchData: PieTouchData(
                        touchCallback: (event, response) {
                          if (!event.isInterestedForInteractions || response?.touchedSection == null) {
                            return;
                          }
                          setState(() => _touched = response!.touchedSection!.touchedSectionIndex);
                        },
                      ),
                      sections: [
                        for (var i = 0; i < entries.length; i++)
                          PieChartSectionData(
                            value: entries[i].value,
                            color: Color(store.category(entries[i].key)?.color ?? 0xFF90A4AE),
                            radius: i == _touched ? 58 : 46,
                            title: total == 0 || entries[i].value / total < 0.06
                                ? ''
                                : '${(entries[i].value / total * 100).round()}%',
                            titleStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12),
                          ),
                      ],
                    ),
                    duration: const Duration(milliseconds: 400),
                  ),
                  IgnorePointer(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _touched >= 0 && _touched < entries.length
                              ? store.category(entries[_touched].key)?.name ?? 'Other'
                              : 'Total',
                          style: theme.textTheme.labelMedium,
                        ),
                        SizedBox(
                          width: 120,
                          child: FittedBox(
                            child: Text(
                              money(store, _touched >= 0 && _touched < entries.length ? entries[_touched].value : total),
                              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            for (var i = 0; i < entries.length; i++) _legendRow(context, store, entries[i], total, i),
          ],
          const SectionHeader('Last 6 months'),
          _TrendChart(month: _month),
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, String label, double v, Color color) {
    final theme = Theme.of(context);
    return Expanded(
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          child: Column(
            children: [
              Text(label, style: theme.textTheme.labelMedium),
              const SizedBox(height: 4),
              FittedBox(
                child: AnimatedMoney(v, compact: true, style: theme.textTheme.titleMedium?.copyWith(color: color, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _legendRow(BuildContext context, AppStore store, MapEntry<String?, double> e, double total, int i) {
    final theme = Theme.of(context);
    final c = store.category(e.key);
    final color = Color(c?.color ?? 0xFF90A4AE);
    final pct = total == 0 ? 0.0 : e.value / total;
    return InkWell(
      onTap: () {
        setState(() => _touched = i);
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => TransactionsView(categoryId: e.key, month: _month)),
        );
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        color: i == _touched ? color.withValues(alpha: 0.1) : Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            IconBubble(icon: c == null ? Icons.category : iconFor(c.icon), color: color, size: 36),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(c?.name ?? 'Uncategorised', style: theme.textTheme.bodyLarge)),
                      Text(money(store, e.value), style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: pct),
                          duration: const Duration(milliseconds: 700),
                          curve: Curves.easeOutCubic,
                          builder: (context, v, _) => ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: v,
                              minHeight: 6,
                              color: color,
                              backgroundColor: color.withValues(alpha: 0.12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 40,
                        child: Text('${(pct * 100).toStringAsFixed(0)}%',
                            textAlign: TextAlign.end, style: theme.textTheme.labelSmall),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrendChart extends StatelessWidget {
  const _TrendChart({required this.month});

  final DateTime month;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final theme = Theme.of(context);
    final months = [for (var i = 5; i >= 0; i--) DateTime(month.year, month.month - i)];
    final data = [
      for (final m in months)
        (() {
          final list = store.txnsBetween(m, DateTime(m.year, m.month + 1)).toList();
          return (store.total(list, TxnType.income), store.total(list, TxnType.expense));
        })(),
    ];
    final maxY = data.fold<double>(0, (s, d) => math.max(s, math.max(d.$1, d.$2)));
    final inc = typeColor(TxnType.income, brightness: theme.brightness);
    final exp = typeColor(TxnType.expense, brightness: theme.brightness);

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
      child: Column(
        children: [
          SizedBox(
            height: 220,
            child: BarChart(
              BarChartData(
                maxY: maxY == 0 ? 100 : maxY * 1.15,
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => theme.colorScheme.inverseSurface,
                    getTooltipItem: (group, _, rod, rodIndex) => BarTooltipItem(
                      '${rodIndex == 0 ? 'Income' : 'Expense'}\n${money(store, rod.toY)}',
                      TextStyle(color: theme.colorScheme.onInverseSurface, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 44,
                      getTitlesWidget: (v, meta) => v == meta.max
                          ? const SizedBox.shrink()
                          : Text(NumberFormat.compact(locale: 'en_IN').format(v), style: theme.textTheme.labelSmall),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (v, meta) => Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(DateFormat('MMM').format(months[v.toInt()]), style: theme.textTheme.labelSmall),
                      ),
                    ),
                  ),
                ),
                barGroups: [
                  for (var i = 0; i < data.length; i++)
                    BarChartGroupData(
                      x: i,
                      barsSpace: 4,
                      barRods: [
                        BarChartRodData(toY: data[i].$1, color: inc, width: 10, borderRadius: BorderRadius.circular(4)),
                        BarChartRodData(toY: data[i].$2, color: exp, width: 10, borderRadius: BorderRadius.circular(4)),
                      ],
                    ),
                ],
              ),
              duration: const Duration(milliseconds: 500),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircleAvatar(radius: 5, backgroundColor: inc),
              const SizedBox(width: 4),
              const Text('Income'),
              const SizedBox(width: 16),
              CircleAvatar(radius: 5, backgroundColor: exp),
              const SizedBox(width: 4),
              const Text('Expense'),
            ],
          ),
        ],
      ),
    );
  }
}
