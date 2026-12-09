import 'package:material_ui/material_ui.dart';

import '../store.dart';
import 'categories.dart';
import 'common.dart';
import 'recurring.dart';

class MorePage extends StatelessWidget {
  const MorePage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final s = store.settings;
    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.category_outlined),
            title: const Text('Categories'),
            subtitle: Text('${store.categories.where((c) => !c.archived).length} categories · add, edit, reorder'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CategoriesPage())),
          ),
          ListTile(
            leading: const Icon(Icons.event_repeat),
            title: const Text('Recurring transactions'),
            subtitle: Text('${store.recurring.where((r) => r.active).length} active'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RecurringPage())),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.account_balance_wallet_outlined),
            title: const Text('Default account'),
            subtitle: Text(store.defaultAccount?.name ?? 'None'),
            onTap: () async {
              final a = await pickAccount(context, title: 'Default account');
              if (a != null) store.updateSettings((s) => s.defaultAccountId = a.id);
            },
          ),
          ListTile(
            leading: const Icon(Icons.currency_exchange),
            title: const Text('Currency symbol'),
            subtitle: Text(s.currency),
            onTap: () async {
              final c = await showDialog<String>(
                context: context,
                builder: (context) => SimpleDialog(
                  title: const Text('Currency'),
                  children: [
                    for (final c in ['₹', '\$', '€', '£', '¥', 'AED ', 'SGD ', 'Rs '])
                      SimpleDialogOption(onPressed: () => Navigator.pop(context, c), child: Text(c.trim())),
                  ],
                ),
              );
              if (c != null) store.updateSettings((s) => s.currency = c);
            },
          ),
          ListTile(
            leading: const Icon(Icons.dark_mode_outlined),
            title: const Text('Theme'),
            subtitle: SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(value: ThemeMode.system, label: Text('Auto')),
                ButtonSegment(value: ThemeMode.light, label: Text('Light')),
                ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
              ],
              selected: {s.themeMode},
              onSelectionChanged: (v) => store.updateSettings((s) => s.themeMode = v.first),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Accent colour', style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: 8),
                ColorPickerRow(
                  value: s.seedColor,
                  onChanged: (c) => store.updateSettings((s) => s.seedColor = c),
                ),
              ],
            ),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.lock_outline),
            title: const Text('Private and offline'),
            subtitle: Text(
              'All your data and photos are stored only on this phone. Nothing is uploaded. '
              '${store.txns.length} transactions, ${store.accounts.length} accounts.',
            ),
          ),
          const AboutListTile(
            icon: Icon(Icons.info_outline),
            applicationName: 'Expense Tracker',
            applicationLegalese: 'Offline expense and income tracker',
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }
}

