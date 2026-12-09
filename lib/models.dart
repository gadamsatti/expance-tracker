import 'package:material_ui/material_ui.dart';

/// Kinds of transaction the app records.
enum TxnType { expense, income, transfer }

/// Kinds of account. Credit cards track an outstanding balance against a limit.
enum AccountType { bank, cash, wallet, savings, creditCard, investment, loan, other }

extension AccountTypeInfo on AccountType {
  String get label => switch (this) {
        AccountType.bank => 'Bank account',
        AccountType.cash => 'Cash',
        AccountType.wallet => 'Wallet / UPI',
        AccountType.savings => 'Savings',
        AccountType.creditCard => 'Credit card',
        AccountType.investment => 'Investment',
        AccountType.loan => 'Loan',
        AccountType.other => 'Other',
      };

  IconData get icon => switch (this) {
        AccountType.bank => Icons.account_balance,
        AccountType.cash => Icons.payments,
        AccountType.wallet => Icons.account_balance_wallet,
        AccountType.savings => Icons.savings,
        AccountType.creditCard => Icons.credit_card,
        AccountType.investment => Icons.trending_up,
        AccountType.loan => Icons.request_quote,
        AccountType.other => Icons.wallet,
      };

  /// Liabilities show their balance as an amount owed.
  bool get isLiability => this == AccountType.creditCard || this == AccountType.loan;
}

enum Frequency { daily, weekly, monthly, yearly }

extension FrequencyInfo on Frequency {
  String label(int every) {
    final unit = switch (this) {
      Frequency.daily => 'day',
      Frequency.weekly => 'week',
      Frequency.monthly => 'month',
      Frequency.yearly => 'year',
    };
    if (every <= 1) {
      return switch (this) {
        Frequency.daily => 'Daily',
        Frequency.weekly => 'Weekly',
        Frequency.monthly => 'Monthly',
        Frequency.yearly => 'Yearly',
      };
    }
    return 'Every $every ${unit}s';
  }
}

/// Icons offered for categories and accounts. Stored by key so release builds
/// can tree-shake the icon font (IconData must stay const).
const Map<String, IconData> kIcons = {
  'food': Icons.restaurant,
  'grocery': Icons.local_grocery_store,
  'coffee': Icons.local_cafe,
  'transport': Icons.directions_bus,
  'fuel': Icons.local_gas_station,
  'car': Icons.directions_car,
  'bike': Icons.two_wheeler,
  'flight': Icons.flight,
  'shopping': Icons.shopping_bag,
  'clothes': Icons.checkroom,
  'home': Icons.home,
  'rent': Icons.house,
  'bills': Icons.receipt_long,
  'electricity': Icons.bolt,
  'water': Icons.water_drop,
  'phone': Icons.smartphone,
  'internet': Icons.wifi,
  'tv': Icons.tv,
  'movie': Icons.movie,
  'music': Icons.music_note,
  'game': Icons.sports_esports,
  'sports': Icons.sports_soccer,
  'fitness': Icons.fitness_center,
  'health': Icons.local_hospital,
  'medicine': Icons.medication,
  'education': Icons.school,
  'book': Icons.menu_book,
  'gift': Icons.card_giftcard,
  'pet': Icons.pets,
  'kids': Icons.child_care,
  'beauty': Icons.spa,
  'travel': Icons.luggage,
  'hotel': Icons.hotel,
  'insurance': Icons.health_and_safety,
  'tax': Icons.gavel,
  'emi': Icons.event_repeat,
  'subscription': Icons.subscriptions,
  'charity': Icons.volunteer_activism,
  'salary': Icons.work,
  'business': Icons.storefront,
  'freelance': Icons.laptop_mac,
  'interest': Icons.percent,
  'investment': Icons.trending_up,
  'rental': Icons.key,
  'refund': Icons.replay,
  'bonus': Icons.emoji_events,
  'cashback': Icons.redeem,
  'money': Icons.attach_money,
  'bank': Icons.account_balance,
  'cash': Icons.payments,
  'wallet': Icons.account_balance_wallet,
  'card': Icons.credit_card,
  'savings': Icons.savings,
  'other': Icons.category,
};

IconData iconFor(String key) => kIcons[key] ?? Icons.category;

/// Palette offered for categories and accounts.
const List<int> kColors = [
  0xFFE57373, 0xFFF06292, 0xFFBA68C8, 0xFF9575CD, 0xFF7986CB, 0xFF64B5F6,
  0xFF4FC3F7, 0xFF4DD0E1, 0xFF4DB6AC, 0xFF81C784, 0xFFAED581, 0xFFDCE775,
  0xFFFFD54F, 0xFFFFB74D, 0xFFFF8A65, 0xFFA1887F, 0xFF90A4AE, 0xFF26A69A,
];

String newId() =>
    '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${_counter++}';
int _counter = 0;

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

class Account {
  Account({
    required this.id,
    required this.name,
    required this.type,
    this.openingBalance = 0,
    this.creditLimit = 0,
    this.billingDay,
    this.dueDay,
    this.color = 0xFF26A69A,
    this.note = '',
    this.archived = false,
  });

  final String id;
  String name;
  AccountType type;

  /// For assets: starting balance. For credit cards/loans: amount owed at start.
  double openingBalance;
  double creditLimit;
  int? billingDay;
  int? dueDay;
  int color;
  String note;
  bool archived;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type.name,
        'openingBalance': openingBalance,
        'creditLimit': creditLimit,
        'billingDay': billingDay,
        'dueDay': dueDay,
        'color': color,
        'note': note,
        'archived': archived,
      };

  factory Account.fromJson(Map<String, dynamic> j) => Account(
        id: j['id'] as String,
        name: j['name'] as String,
        type: AccountType.values.byName(j['type'] as String),
        openingBalance: (j['openingBalance'] as num?)?.toDouble() ?? 0,
        creditLimit: (j['creditLimit'] as num?)?.toDouble() ?? 0,
        billingDay: j['billingDay'] as int?,
        dueDay: j['dueDay'] as int?,
        color: j['color'] as int? ?? 0xFF26A69A,
        note: j['note'] as String? ?? '',
        archived: j['archived'] as bool? ?? false,
      );
}

class Category {
  Category({
    required this.id,
    required this.name,
    required this.type,
    required this.icon,
    required this.color,
    this.archived = false,
  });

  final String id;
  String name;

  /// Either [TxnType.expense] or [TxnType.income].
  TxnType type;
  String icon;
  int color;
  bool archived;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type.name,
        'icon': icon,
        'color': color,
        'archived': archived,
      };

  factory Category.fromJson(Map<String, dynamic> j) => Category(
        id: j['id'] as String,
        name: j['name'] as String,
        type: TxnType.values.byName(j['type'] as String),
        icon: j['icon'] as String? ?? 'other',
        color: j['color'] as int? ?? 0xFF90A4AE,
        archived: j['archived'] as bool? ?? false,
      );
}

class Txn {
  Txn({
    required this.id,
    required this.type,
    required this.amount,
    required this.accountId,
    required this.date,
    this.categoryId,
    this.toAccountId,
    this.note = '',
    List<String>? photos,
    this.recurringId,
  }) : photos = photos ?? [];

  final String id;
  TxnType type;
  double amount;
  String accountId;

  /// Destination account for transfers (e.g. paying a credit card bill).
  String? toAccountId;
  String? categoryId;
  DateTime date;
  String note;

  /// Absolute paths of photos saved in the app's private storage.
  List<String> photos;
  String? recurringId;

  Txn copy() => Txn.fromJson(toJson());

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'amount': amount,
        'accountId': accountId,
        'toAccountId': toAccountId,
        'categoryId': categoryId,
        'date': date.toIso8601String(),
        'note': note,
        'photos': photos,
        'recurringId': recurringId,
      };

  factory Txn.fromJson(Map<String, dynamic> j) => Txn(
        id: j['id'] as String,
        type: TxnType.values.byName(j['type'] as String),
        amount: (j['amount'] as num).toDouble(),
        accountId: j['accountId'] as String,
        toAccountId: j['toAccountId'] as String?,
        categoryId: j['categoryId'] as String?,
        date: DateTime.parse(j['date'] as String),
        note: j['note'] as String? ?? '',
        photos: (j['photos'] as List?)?.cast<String>() ?? [],
        recurringId: j['recurringId'] as String?,
      );
}

/// A rule that creates a transaction on a schedule (rent, salary, EMI, SIP...).
class Recurring {
  Recurring({
    required this.id,
    required this.type,
    required this.amount,
    required this.accountId,
    required this.frequency,
    required this.startDate,
    required this.nextDate,
    this.every = 1,
    this.categoryId,
    this.toAccountId,
    this.note = '',
    this.endDate,
    this.active = true,
  });

  final String id;
  TxnType type;
  double amount;
  String accountId;
  String? toAccountId;
  String? categoryId;
  String note;
  Frequency frequency;
  int every;
  DateTime startDate;
  DateTime nextDate;
  DateTime? endDate;
  bool active;

  /// The date after [from], keeping the start date's day of month where possible.
  DateTime advance(DateTime from) {
    switch (frequency) {
      case Frequency.daily:
        return DateTime(from.year, from.month, from.day + every);
      case Frequency.weekly:
        return DateTime(from.year, from.month, from.day + 7 * every);
      case Frequency.monthly:
        return _addMonths(from, every, startDate.day);
      case Frequency.yearly:
        return _addMonths(from, 12 * every, startDate.day);
    }
  }

  static DateTime _addMonths(DateTime from, int months, int anchorDay) {
    final m = from.month - 1 + months;
    final y = from.year + m ~/ 12;
    final month = m % 12 + 1;
    final lastDay = DateTime(y, month + 1, 0).day;
    return DateTime(y, month, anchorDay > lastDay ? lastDay : anchorDay);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'amount': amount,
        'accountId': accountId,
        'toAccountId': toAccountId,
        'categoryId': categoryId,
        'note': note,
        'frequency': frequency.name,
        'every': every,
        'startDate': startDate.toIso8601String(),
        'nextDate': nextDate.toIso8601String(),
        'endDate': endDate?.toIso8601String(),
        'active': active,
      };

  factory Recurring.fromJson(Map<String, dynamic> j) => Recurring(
        id: j['id'] as String,
        type: TxnType.values.byName(j['type'] as String),
        amount: (j['amount'] as num).toDouble(),
        accountId: j['accountId'] as String,
        toAccountId: j['toAccountId'] as String?,
        categoryId: j['categoryId'] as String?,
        note: j['note'] as String? ?? '',
        frequency: Frequency.values.byName(j['frequency'] as String),
        every: j['every'] as int? ?? 1,
        startDate: DateTime.parse(j['startDate'] as String),
        nextDate: DateTime.parse(j['nextDate'] as String),
        endDate: j['endDate'] == null ? null : DateTime.parse(j['endDate'] as String),
        active: j['active'] as bool? ?? true,
      );
}
