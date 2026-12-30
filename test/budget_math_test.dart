import 'package:flutter_test/flutter_test.dart';
import 'package:personal_budget_analyser/budget_math.dart';

BudgetTransaction tx(
  String id,
  TxType type,
  double amount,
  String category,
  int day, [
  String note = '',
]) => BudgetTransaction(
  id: id,
  type: type,
  amount: amount,
  category: category,
  date: DateTime(2026, 12, day),
  note: note,
);

void main() {
  final sample = [
    tx('1', TxType.income, 40000, 'Salary', 1),
    tx('2', TxType.income, 5000, 'Side work', 10),
    tx('3', TxType.expense, 12000, 'Rent', 2),
    tx('4', TxType.expense, 6000, 'Food', 3),
    tx('5', TxType.expense, 2000, 'Transport', 4),
    tx('6', TxType.expense, 1000, 'Food', 5, 'market'),
  ];
  final budgets = [const CategoryBudget(category: 'Food', limit: 6000)];

  test('monthly summary maths is correct', () {
    final s = monthlySummary(sample, budgets, 2026, 12);
    expect(s.totalIncome, 45000);
    expect(s.totalSpending, 21000);
    expect(s.moneyLeft, 24000);
    expect(s.savingsRatePercent, closeTo(53.3333, 0.001));
    expect(s.averageDailySpending, closeTo(21000 / 31, 0.001));
    expect(s.biggestExpense?.category, 'Rent');
    expect(s.biggestExpense?.amount, 12000);
  });

  test('spending by category, percent and over-budget warning', () {
    final s = monthlySummary(sample, budgets, 2026, 12);
    final food = s.byCategory.firstWhere((c) => c.category == 'Food');
    expect(food.total, 7000);
    expect(food.percentOfSpending, closeTo(33.3333, 0.001));
    expect(food.isOverBudget, isTrue);
    expect(food.overBy, 1000);
    final rent = s.byCategory.firstWhere((c) => c.category == 'Rent');
    expect(rent.isOverBudget, isFalse);
  });

  test('category spaces do not split a category or hide its budget', () {
    final s = monthlySummary(
      [
        tx('1', TxType.expense, 1000, ' Food ', 1),
        tx('2', TxType.expense, 2000, 'Food', 2),
      ],
      [const CategoryBudget(category: 'Food', limit: 2500)],
      2026,
      12,
    );
    expect(s.byCategory.length, 1);
    final food = s.byCategory.single;
    expect(food.category, 'Food');
    expect(food.total, 3000);
    expect(food.isOverBudget, isTrue);
    expect(food.overBy, 500);
  });

  test('category capital letters do not split totals or hide budget', () {
    final s = monthlySummary(
      [
        tx('1', TxType.expense, 1000, 'food', 1),
        tx('2', TxType.expense, 2000, 'Food', 2),
      ],
      [const CategoryBudget(category: 'FOOD', limit: 2500)],
      2026,
      12,
    );
    expect(s.byCategory.length, 1);
    final food = s.byCategory.single;
    expect(food.total, 3000);
    expect(food.isOverBudget, isTrue);
    expect(food.overBy, 500);
    expect(
      filterTransactions(
        [tx('3', TxType.expense, 500, 'food', 3)],
        category: 'Food',
      ).length,
      1,
    );
  });

  test('double spaces inside a category do not split it', () {
    final rows = [
      tx('1', TxType.expense, 1000, 'Eating  out', 1),
      tx('2', TxType.expense, 2000, 'Eating out', 2),
    ];
    final s = monthlySummary(
      rows,
      [const CategoryBudget(category: 'Eating out', limit: 2500)],
      2026,
      12,
    );
    expect(s.byCategory.length, 1);
    expect(s.byCategory.single.category, 'Eating out');
    expect(s.byCategory.single.total, 3000);
    expect(s.byCategory.single.overBy, 500);
    expect(filterTransactions(rows, category: 'Eating out').length, 2);
  });

  test('other months are not counted', () {
    final withNovember = [
      ...sample,
      BudgetTransaction(
        id: '7',
        type: TxType.expense,
        amount: 9999,
        category: 'Food',
        date: DateTime(2026, 11, 15),
      ),
    ];
    final s = monthlySummary(withNovember, budgets, 2026, 12);
    expect(s.totalSpending, 21000);
  });

  test('no income means savings rate is 0, not a crash', () {
    final s = monthlySummary(
      [tx('1', TxType.expense, 500, 'Food', 1)],
      [],
      2026,
      12,
    );
    expect(s.savingsRatePercent, 0);
    expect(s.moneyLeft, -500);
  });

  test('search and filter', () {
    expect(filterTransactions(sample, query: 'market').length, 1);
    expect(filterTransactions(sample, category: 'Food').length, 2);
    expect(filterTransactions(sample, category: ' Food ').length, 2);
    expect(
      filterTransactions([
        tx('7', TxType.expense, 500, ' Food ', 6),
      ], category: 'Food').length,
      1,
    );
    expect(
      filterTransactions(
        sample,
        year: 2026,
        month: 12,
        type: TxType.income,
      ).length,
      2,
    );
  });

  test('search ignores double spaces in the note and the query', () {
    final rows = [tx('7', TxType.expense, 500, 'Food', 6, 'market  shop')];
    expect(filterTransactions(rows, query: 'market shop').length, 1);
    expect(filterTransactions(rows, query: '  market   shop  ').length, 1);
    expect(filterTransactions(rows, query: 'pharmacy').length, 0);
  });

  test('validation', () {
    expect(validateTransaction(amount: 0, category: 'Food'), isNotNull);
    expect(validateTransaction(amount: null, category: 'Food'), isNotNull);
    expect(validateTransaction(amount: 100, category: ' '), isNotNull);
    expect(validateTransaction(amount: 100, category: 'Food'), isNull);
    expect(validateTransaction(amount: double.nan, category: 'Food'), isNotNull);
    expect(validateTransaction(amount: double.infinity, category: 'Food'), isNotNull);
  });

  test('json round trip keeps the transaction', () {
    final original = sample.first;
    final restored = BudgetTransaction.fromJson(original.toJson());
    expect(restored.amount, original.amount);
    expect(restored.category, original.category);
    expect(restored.type, original.type);
    expect(restored.date, original.date);
  });
}
