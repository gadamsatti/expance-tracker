import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'models.dart';

/// Where the app's data lives. Everything stays on the device.
abstract class Storage {
  Future<String?> read();
  Future<void> write(String data);

  /// Folder for photo attachments, or null when photos aren't supported (tests).
  Future<Directory?> attachmentsDir();
}

class FileStorage implements Storage {
  Future<Directory> _root() => getApplicationDocumentsDirectory();

  Future<File> _file() async => File(p.join((await _root()).path, 'expense_data.json'));

  @override
  Future<String?> read() async {
    final f = await _file();
    if (await f.exists()) return f.readAsString();
    final backup = File('${f.path}.bak');
    if (await backup.exists()) return backup.readAsString();
    return null;
  }

  @override
  Future<void> write(String data) async {
    final f = await _file();
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(data, flush: true);
    if (await f.exists()) await f.copy('${f.path}.bak');
    await tmp.rename(f.path);
  }

  @override
  Future<Directory?> attachmentsDir() async {
    final dir = Directory(p.join((await _root()).path, 'attachments'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }
}

class MemoryStorage implements Storage {
  MemoryStorage([this.data]);
  String? data;

  @override
  Future<String?> read() async => data;

  @override
  Future<void> write(String data) async => this.data = data;

  @override
  Future<Directory?> attachmentsDir() async => null;
}

class Settings {
  String currency = '₹';
  ThemeMode themeMode = ThemeMode.system;
  int seedColor = 0xFF00897B;
  String? defaultAccountId;

  Map<String, dynamic> toJson() => {
        'currency': currency,
        'themeMode': themeMode.name,
        'seedColor': seedColor,
        'defaultAccountId': defaultAccountId,
      };

  void load(Map<String, dynamic>? j) {
    if (j == null) return;
    currency = j['currency'] as String? ?? currency;
    themeMode = ThemeMode.values.asNameMap()[j['themeMode']] ?? themeMode;
    seedColor = j['seedColor'] as int? ?? seedColor;
    defaultAccountId = j['defaultAccountId'] as String?;
  }
}

/// Holds all app data in memory and saves it to [Storage] on every change.
class AppStore extends ChangeNotifier {
  AppStore(this.storage);

  final Storage storage;
  final settings = Settings();
  final List<Account> accounts = [];
  final List<Category> categories = [];
  final List<Txn> txns = [];
  final List<Recurring> recurring = [];
  bool loaded = false;

  Future<void> _pendingSave = Future.value();

  Future<void> load() async {
    final raw = await storage.read();
    if (raw == null) {
      _seed();
    } else {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      settings.load(j['settings'] as Map<String, dynamic>?);
      accounts.addAll([for (final a in j['accounts'] as List? ?? []) Account.fromJson(a)]);
      categories.addAll([for (final c in j['categories'] as List? ?? []) Category.fromJson(c)]);
      txns.addAll([for (final t in j['txns'] as List? ?? []) Txn.fromJson(t)]);
      recurring.addAll([for (final r in j['recurring'] as List? ?? []) Recurring.fromJson(r)]);
    }
    _sortTxns();
    processRecurring(save: false);
    loaded = true;
    await _save();
    notifyListeners();
  }

  void _seed() {
    accounts.addAll([
      Account(id: 'cash', name: 'Cash', type: AccountType.cash, color: 0xFF81C784),
      Account(id: 'bank', name: 'Bank', type: AccountType.bank, color: 0xFF64B5F6),
    ]);
    settings.defaultAccountId = 'cash';
    var i = 0;
    Category c(String name, TxnType type, String icon) =>
        Category(id: 'c${i++}', name: name, type: type, icon: icon, color: kColors[(i * 5) % kColors.length]);
    categories.addAll([
      c('Food & Dining', TxnType.expense, 'food'),
      c('Groceries', TxnType.expense, 'grocery'),
      c('Transport', TxnType.expense, 'transport'),
      c('Fuel', TxnType.expense, 'fuel'),
      c('Shopping', TxnType.expense, 'shopping'),
      c('Bills & Utilities', TxnType.expense, 'bills'),
      c('Rent', TxnType.expense, 'rent'),
      c('Mobile & Internet', TxnType.expense, 'phone'),
      c('Entertainment', TxnType.expense, 'movie'),
      c('Health', TxnType.expense, 'health'),
      c('Education', TxnType.expense, 'education'),
      c('Travel', TxnType.expense, 'travel'),
      c('Personal care', TxnType.expense, 'beauty'),
      c('Gifts', TxnType.expense, 'gift'),
      c('EMI & Loans', TxnType.expense, 'emi'),
      c('Insurance', TxnType.expense, 'insurance'),
      c('Subscriptions', TxnType.expense, 'subscription'),
      c('Other expense', TxnType.expense, 'other'),
      c('Salary', TxnType.income, 'salary'),
      c('Business', TxnType.income, 'business'),
      c('Freelance', TxnType.income, 'freelance'),
      c('Interest', TxnType.income, 'interest'),
      c('Investments', TxnType.income, 'investment'),
      c('Rental income', TxnType.income, 'rental'),
      c('Bonus', TxnType.income, 'bonus'),
      c('Refund', TxnType.income, 'refund'),
      c('Cashback', TxnType.income, 'cashback'),
      c('Gifts received', TxnType.income, 'gift'),
      c('Other income', TxnType.income, 'money'),
    ]);
  }

  String toJsonString() => jsonEncode({
        'version': 1,
        'settings': settings.toJson(),
        'accounts': [for (final a in accounts) a.toJson()],
        'categories': [for (final c in categories) c.toJson()],
        'txns': [for (final t in txns) t.toJson()],
        'recurring': [for (final r in recurring) r.toJson()],
      });

  Future<void> _save() {
    final data = toJsonString();
    return _pendingSave = _pendingSave.then((_) => storage.write(data));
  }

  /// Call after mutating any object in place.
  void changed() {
    _sortTxns();
    notifyListeners();
    _save();
  }

  void _sortTxns() => txns.sort((a, b) => b.date.compareTo(a.date));

  // ---------- Lookups ----------

  Account? account(String? id) => _find(accounts, (a) => a.id == id);
  Category? category(String? id) => _find(categories, (c) => c.id == id);

  static T? _find<T>(List<T> list, bool Function(T) test) {
    for (final x in list) {
      if (test(x)) return x;
    }
    return null;
  }

  List<Account> get activeAccounts => accounts.where((a) => !a.archived).toList();

  List<Category> categoriesFor(TxnType type) =>
      categories.where((c) => c.type == type && !c.archived).toList();

  Account? get defaultAccount =>
      account(settings.defaultAccountId) ?? (activeAccounts.isEmpty ? null : activeAccounts.first);

  /// How often each category is used, so quick-add can show favourites first.
  List<Category> categoriesByUse(TxnType type) {
    final counts = <String, int>{};
    for (final t in txns.take(300)) {
      if (t.categoryId != null) counts[t.categoryId!] = (counts[t.categoryId!] ?? 0) + 1;
    }
    final list = categoriesFor(type);
    final order = {for (var i = 0; i < list.length; i++) list[i].id: i};
    list.sort((a, b) {
      final d = (counts[b.id] ?? 0).compareTo(counts[a.id] ?? 0);
      return d != 0 ? d : order[a.id]!.compareTo(order[b.id]!);
    });
    return list;
  }

  /// Balance for assets; amount owed for credit cards and loans.
  double balance(Account a) {
    final sign = a.type.isLiability ? -1 : 1;
    var b = a.openingBalance;
    for (final t in txns) {
      if (t.accountId == a.id) {
        b += switch (t.type) {
          TxnType.income => sign * t.amount,
          TxnType.expense || TxnType.transfer => -sign * t.amount,
        };
      }
      if (t.type == TxnType.transfer && t.toAccountId == a.id) b += sign * t.amount;
    }
    return b;
  }

  /// Signed value toward net worth (liabilities count negative).
  double netValue(Account a) => a.type.isLiability ? -balance(a) : balance(a);

  double get netWorth => activeAccounts.fold(0, (s, a) => s + netValue(a));

  Iterable<Txn> txnsBetween(DateTime from, DateTime to) =>
      txns.where((t) => !t.date.isBefore(from) && t.date.isBefore(to));

  double total(Iterable<Txn> list, TxnType type) =>
      list.where((t) => t.type == type).fold(0, (s, t) => s + t.amount);

  // ---------- Mutations ----------

  void addTxn(Txn t) {
    txns.add(t);
    changed();
  }

  void updateTxn(Txn t) {
    final i = txns.indexWhere((x) => x.id == t.id);
    if (i >= 0) txns[i] = t;
    changed();
  }

  void removeTxn(Txn t) {
    txns.removeWhere((x) => x.id == t.id);
    changed();
  }

  void upsertAccount(Account a) {
    if (!accounts.any((x) => x.id == a.id)) accounts.add(a);
    settings.defaultAccountId ??= a.id;
    changed();
  }

  bool accountInUse(Account a) =>
      txns.any((t) => t.accountId == a.id || t.toAccountId == a.id) ||
      recurring.any((r) => r.accountId == a.id || r.toAccountId == a.id);

  void deleteAccount(Account a) {
    accounts.removeWhere((x) => x.id == a.id);
    if (settings.defaultAccountId == a.id) {
      settings.defaultAccountId = activeAccounts.isEmpty ? null : activeAccounts.first.id;
    }
    changed();
  }

  void upsertCategory(Category c) {
    if (!categories.any((x) => x.id == c.id)) categories.add(c);
    changed();
  }

  bool categoryInUse(Category c) =>
      txns.any((t) => t.categoryId == c.id) || recurring.any((r) => r.categoryId == c.id);

  void deleteCategory(Category c) {
    categories.removeWhere((x) => x.id == c.id);
    changed();
  }

  /// [newIndex] is the final position, after removing the item.
  void reorderCategories(TxnType type, int oldIndex, int newIndex) {
    final list = categories.where((c) => c.type == type).toList();
    final item = list.removeAt(oldIndex);
    list.insert(newIndex.clamp(0, list.length), item);
    categories
      ..removeWhere((c) => c.type == type)
      ..addAll(list);
    changed();
  }

  void upsertRecurring(Recurring r) {
    if (!recurring.any((x) => x.id == r.id)) recurring.add(r);
    processRecurring(save: false);
    changed();
  }

  void deleteRecurring(Recurring r) {
    recurring.removeWhere((x) => x.id == r.id);
    changed();
  }

  /// Creates every transaction that recurring rules owe up to [now].
  /// Returns how many were created.
  int processRecurring({DateTime? now, bool save = true}) {
    final today = dateOnly(now ?? DateTime.now());
    var created = 0;
    for (final r in recurring) {
      if (!r.active) continue;
      var guard = 0;
      while (!r.nextDate.isAfter(today) && guard++ < 1000) {
        if (r.endDate != null && r.nextDate.isAfter(r.endDate!)) {
          r.active = false;
          break;
        }
        txns.add(Txn(
          id: newId(),
          type: r.type,
          amount: r.amount,
          accountId: r.accountId,
          toAccountId: r.toAccountId,
          categoryId: r.categoryId,
          date: DateTime(r.nextDate.year, r.nextDate.month, r.nextDate.day, 9),
          note: r.note,
          recurringId: r.id,
        ));
        created++;
        r.nextDate = r.advance(r.nextDate);
      }
    }
    if (created > 0 && save) changed();
    return created;
  }

  void updateSettings(void Function(Settings s) edit) {
    edit(settings);
    changed();
  }
}

/// Makes the [AppStore] available to the widget tree.
class StoreScope extends InheritedNotifier<AppStore> {
  const StoreScope({super.key, required AppStore store, required super.child})
      : super(notifier: store);

  static AppStore of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;

  /// Reads the store without listening to changes.
  static AppStore read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}
