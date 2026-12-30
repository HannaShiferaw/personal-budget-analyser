/// Pure Dart budget maths. No Flutter imports here, so this file can be
/// tested on its own. All amounts are in ETB.

enum TxType { income, expense }

class BudgetTransaction {
  final String id;
  final TxType type;
  final double amount;
  final String category;
  final DateTime date;
  final String note;

  const BudgetTransaction({
    required this.id,
    required this.type,
    required this.amount,
    required this.category,
    required this.date,
    this.note = '',
  });

  bool get isIncome => type == TxType.income;
  bool get isExpense => type == TxType.expense;

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type.name,
    'amount': amount,
    'category': category,
    'date': date.toIso8601String(),
    'note': note,
  };

  factory BudgetTransaction.fromJson(Map<String, dynamic> json) {
    return BudgetTransaction(
      id: json['id'] as String,
      type: json['type'] == 'income' ? TxType.income : TxType.expense,
      amount: (json['amount'] as num).toDouble(),
      category: json['category'] as String,
      date: DateTime.parse(json['date'] as String),
      note: (json['note'] as String?) ?? '',
    );
  }
}

class CategoryBudget {
  final String category;
  final double limit;

  const CategoryBudget({required this.category, required this.limit});

  Map<String, dynamic> toJson() => {'category': category, 'limit': limit};

  factory CategoryBudget.fromJson(Map<String, dynamic> json) {
    return CategoryBudget(
      category: json['category'] as String,
      limit: (json['limit'] as num).toDouble(),
    );
  }
}

class CategorySpending {
  final String category;
  final double total;

  /// Share of all spending that month, 0 to 100.
  final double percentOfSpending;
  final double? budgetLimit;

  const CategorySpending({
    required this.category,
    required this.total,
    required this.percentOfSpending,
    this.budgetLimit,
  });

  bool get isOverBudget => budgetLimit != null && total > budgetLimit!;
  double get overBy => isOverBudget ? total - budgetLimit! : 0;
}

class MonthSummary {
  final double totalIncome;
  final double totalSpending;
  final double moneyLeft;

  /// Money left as a percent of income. 0 when there is no income.
  final double savingsRatePercent;
  final double averageDailySpending;
  final BudgetTransaction? biggestExpense;
  final List<CategorySpending> byCategory;

  const MonthSummary({
    required this.totalIncome,
    required this.totalSpending,
    required this.moneyLeft,
    required this.savingsRatePercent,
    required this.averageDailySpending,
    required this.biggestExpense,
    required this.byCategory,
  });
}

bool isInMonth(DateTime date, int year, int month) =>
    date.year == year && date.month == month;

int daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

/// Lowercase text with every run of spaces collapsed to one space, so
/// searching "market shop" still finds a note typed as "market  shop".
String normalizeSearchText(String text) =>
    text.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

List<BudgetTransaction> filterTransactions(
  List<BudgetTransaction> all, {
  String query = '',
  String? category,
  int? year,
  int? month,
  TxType? type,
}) {
  final q = normalizeSearchText(query);
  return all.where((t) {
    if (category != null &&
        normalizeSearchText(t.category) != normalizeSearchText(category)) {
      return false;
    }
    if (type != null && t.type != type) return false;
    if (year != null && month != null && !isInMonth(t.date, year, month)) {
      return false;
    }
    if (q.isNotEmpty &&
        !normalizeSearchText(t.category).contains(q) &&
        !normalizeSearchText(t.note).contains(q)) {
      return false;
    }
    return true;
  }).toList()..sort((a, b) => b.date.compareTo(a.date));
}

MonthSummary monthlySummary(
  List<BudgetTransaction> all,
  List<CategoryBudget> budgets,
  int year,
  int month,
) {
  final inMonth = all.where((t) => isInMonth(t.date, year, month)).toList();
  final income = inMonth
      .where((t) => t.isIncome)
      .fold(0.0, (s, t) => s + t.amount);
  final expenses = inMonth.where((t) => t.isExpense).toList();
  final spending = expenses.fold(0.0, (s, t) => s + t.amount);
  final left = income - spending;
  final savingsRate = income > 0 ? left / income * 100 : 0.0;

  BudgetTransaction? biggest;
  for (final t in expenses) {
    if (biggest == null || t.amount > biggest.amount) biggest = t;
  }

  final totals = <String, double>{};
  final displayNames = <String, String>{};
  for (final t in expenses) {
    final category = t.category.trim().replaceAll(RegExp(r'\s+'), ' ');
    final key = category.toLowerCase();
    displayNames.putIfAbsent(key, () => category);
    totals[key] = (totals[key] ?? 0) + t.amount;
  }
  final limits = {
    for (final b in budgets) normalizeSearchText(b.category): b.limit,
  };
  final byCategory =
      totals.entries
          .map(
            (e) => CategorySpending(
              category: displayNames[e.key]!,
              total: e.value,
              percentOfSpending: spending > 0 ? e.value / spending * 100 : 0,
              budgetLimit: limits[e.key],
            ),
          )
          .toList()
        ..sort((a, b) => b.total.compareTo(a.total));

  return MonthSummary(
    totalIncome: income,
    totalSpending: spending,
    moneyLeft: left,
    savingsRatePercent: savingsRate,
    averageDailySpending: spending / daysInMonth(year, month),
    biggestExpense: biggest,
    byCategory: byCategory,
  );
}

String? validateTransaction({
  required double? amount,
  required String category,
}) {
  if (amount == null || !amount.isFinite || amount <= 0) {
    return 'Amount must be a number bigger than 0.';
  }
  if (category.trim().isEmpty) return 'Category is required.';
  return null;
}
