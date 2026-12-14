import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'budget_math.dart';

void main() => runApp(const BudgetApp());

class BudgetApp extends StatelessWidget {
  const BudgetApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Personal Budget Analyser',
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF2E7D5B),
        useMaterial3: true,
      ),
      home: const HomePage(),
    );
  }
}

String etb(double amount) => '${amount.toStringAsFixed(0)} ETB';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<BudgetTransaction> _transactions = [];
  List<CategoryBudget> _budgets = [];
  String _query = '';
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final txJson = prefs.getString('transactions');
    final budgetJson = prefs.getString('budgets');
    setState(() {
      if (txJson == null) {
        _transactions = _sampleData();
        _budgets = const [
          CategoryBudget(category: 'Food', limit: 6000),
          CategoryBudget(category: 'Transport', limit: 3000),
        ];
        _save();
      } else {
        _transactions = (jsonDecode(txJson) as List)
            .map((e) => BudgetTransaction.fromJson(e as Map<String, dynamic>))
            .toList();
        _budgets = budgetJson == null
            ? []
            : (jsonDecode(budgetJson) as List)
                  .map(
                    (e) => CategoryBudget.fromJson(e as Map<String, dynamic>),
                  )
                  .toList();
      }
      _loaded = true;
    });
  }

  // Sample data only, in ETB. Not real finances.
  List<BudgetTransaction> _sampleData() {
    final now = DateTime.now();
    BudgetTransaction sample(
      String id,
      TxType type,
      double amount,
      String category,
      int day,
      String note,
    ) => BudgetTransaction(
      id: id,
      type: type,
      amount: amount,
      category: category,
      date: DateTime(now.year, now.month, day),
      note: note,
    );
    return [
      sample('s1', TxType.income, 40000, 'Salary', 1, 'sample salary'),
      sample('s2', TxType.income, 5000, 'Side work', 10, 'sample side work'),
      sample('s3', TxType.expense, 12000, 'Rent', 2, 'sample rent'),
      sample('s4', TxType.expense, 6000, 'Food', 3, 'sample food'),
      sample('s5', TxType.expense, 2000, 'Transport', 4, 'sample transport'),
      sample('s6', TxType.expense, 1000, 'Food', 5, 'sample market'),
    ];
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'transactions',
      jsonEncode(_transactions.map((t) => t.toJson()).toList()),
    );
    await prefs.setString(
      'budgets',
      jsonEncode(_budgets.map((b) => b.toJson()).toList()),
    );
  }

  Future<void> _addOrEdit([BudgetTransaction? existing]) async {
    final result = await showDialog<BudgetTransaction>(
      context: context,
      builder: (_) => TransactionForm(existing: existing),
    );
    if (result == null) return;
    setState(() {
      if (existing == null) {
        _transactions.add(result);
      } else {
        final i = _transactions.indexWhere((t) => t.id == existing.id);
        if (i >= 0) _transactions[i] = result;
      }
    });
    await _save();
  }

  Future<void> _delete(BudgetTransaction t) async {
    setState(() => _transactions.removeWhere((x) => x.id == t.id));
    await _save();
  }

  Future<void> _setBudget() async {
    final categoryController = TextEditingController();
    final limitController = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Set a category budget'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: categoryController,
              decoration: const InputDecoration(labelText: 'Category'),
            ),
            TextField(
              controller: limitController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Monthly limit (ETB)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved != true) return;
    final limit = double.tryParse(limitController.text);
    final category = categoryController.text.trim();
    if (limit == null || limit <= 0 || category.isEmpty) return;
    setState(() {
      _budgets = [
        ..._budgets.where((b) => b.category != category),
        CategoryBudget(category: category, limit: limit),
      ];
    });
    await _save();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final summary = monthlySummary(
      _transactions,
      _budgets,
      now.year,
      now.month,
    );
    final visible = filterTransactions(_transactions, query: _query);

    return Scaffold(
      appBar: AppBar(title: const Text('Personal Budget Analyser')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addOrEdit(),
        icon: const Icon(Icons.add),
        label: const Text('Add'),
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'This month',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        Text('Total income: ${etb(summary.totalIncome)}'),
                        Text('Total spending: ${etb(summary.totalSpending)}'),
                        Text('Money left: ${etb(summary.moneyLeft)}'),
                        Text(
                          'Savings rate: ${summary.savingsRatePercent.toStringAsFixed(1)}%',
                        ),
                        Text(
                          'Average daily spending: ${etb(summary.averageDailySpending)}',
                        ),
                        if (summary.biggestExpense != null)
                          Text(
                            'Biggest expense: ${summary.biggestExpense!.category}, ${etb(summary.biggestExpense!.amount)}',
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Spending by category',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    TextButton(
                      onPressed: _setBudget,
                      child: const Text('Set budget'),
                    ),
                  ],
                ),
                if (summary.byCategory.isEmpty)
                  const Text('No spending this month yet.'),
                for (final c in summary.byCategory)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(c.category),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        LinearProgressIndicator(
                          value: c.percentOfSpending / 100,
                        ),
                        if (c.isOverBudget)
                          Text(
                            'Over budget by ${etb(c.overBy)} (limit ${etb(c.budgetLimit!)})',
                            style: const TextStyle(color: Colors.red),
                          ),
                      ],
                    ),
                    trailing: Text(
                      '${etb(c.total)}\n${c.percentOfSpending.toStringAsFixed(1)}%',
                      textAlign: TextAlign.right,
                    ),
                  ),
                const SizedBox(height: 16),
                TextField(
                  decoration: const InputDecoration(
                    labelText: 'Search transactions',
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (value) => setState(() => _query = value),
                ),
                const SizedBox(height: 8),
                for (final t in visible)
                  ListTile(
                    leading: Icon(
                      t.isIncome ? Icons.arrow_downward : Icons.arrow_upward,
                      color: t.isIncome ? Colors.green : Colors.red,
                    ),
                    title: Text(t.category),
                    subtitle: Text(
                      '${t.date.year}-${t.date.month.toString().padLeft(2, '0')}-${t.date.day.toString().padLeft(2, '0')}${t.note.isEmpty ? '' : ' · ${t.note}'}',
                    ),
                    trailing: Text('${t.isIncome ? '+' : '-'}${etb(t.amount)}'),
                    onTap: () => _addOrEdit(t),
                    onLongPress: () => _delete(t),
                  ),
                const SizedBox(height: 72),
                const Text(
                  'Tip: tap a transaction to edit it. Long press to delete it.',
                ),
              ],
            ),
    );
  }
}

class TransactionForm extends StatefulWidget {
  final BudgetTransaction? existing;

  const TransactionForm({super.key, this.existing});

  @override
  State<TransactionForm> createState() => _TransactionFormState();
}

class _TransactionFormState extends State<TransactionForm> {
  late TxType _type;
  late final TextEditingController _amount;
  late final TextEditingController _category;
  late final TextEditingController _note;
  late DateTime _date;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _type = e?.type ?? TxType.expense;
    _amount = TextEditingController(text: e?.amount.toStringAsFixed(0) ?? '');
    _category = TextEditingController(text: e?.category ?? '');
    _note = TextEditingController(text: e?.note ?? '');
    _date = e?.date ?? DateTime.now();
  }

  @override
  void dispose() {
    _amount.dispose();
    _category.dispose();
    _note.dispose();
    super.dispose();
  }

  void _submit() {
    final amount = double.tryParse(_amount.text);
    final error = validateTransaction(amount: amount, category: _category.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.pop(
      context,
      BudgetTransaction(
        id:
            widget.existing?.id ??
            DateTime.now().microsecondsSinceEpoch.toString(),
        type: _type,
        amount: amount!,
        category: _category.text.trim(),
        date: _date,
        note: _note.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.existing == null ? 'Add transaction' : 'Edit transaction',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SegmentedButton<TxType>(
              segments: const [
                ButtonSegment(value: TxType.income, label: Text('Income')),
                ButtonSegment(value: TxType.expense, label: Text('Expense')),
              ],
              selected: {_type},
              onSelectionChanged: (s) => setState(() => _type = s.first),
            ),
            TextField(
              controller: _amount,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Amount (ETB)'),
            ),
            TextField(
              controller: _category,
              decoration: const InputDecoration(
                labelText: 'Category, for example Food',
              ),
            ),
            TextField(
              controller: _note,
              decoration: const InputDecoration(labelText: 'Note (optional)'),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  '${_date.year}-${_date.month.toString().padLeft(2, '0')}-${_date.day.toString().padLeft(2, '0')}',
                ),
                TextButton(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _date,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2100),
                    );
                    if (picked != null) setState(() => _date = picked);
                  },
                  child: const Text('Pick date'),
                ),
              ],
            ),
            if (_error != null)
              Text(_error!, style: const TextStyle(color: Colors.red)),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Save')),
      ],
    );
  }
}
