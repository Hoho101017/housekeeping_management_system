import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:housekeeping_management_system/core/themes/app_theme.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'package:housekeeping_management_system/features/finance/data/expense.dart';
import 'package:housekeeping_management_system/features/finance/data/expense_type.dart';
import 'package:housekeeping_management_system/features/finance/providers/expense_providers.dart';
import 'package:housekeeping_management_system/features/finance/presentation/widgets/expense_details_sheet.dart';

/// Past expense records (opened from the list icon on the Expenses screen).
class ExpenseRecordsPage extends ConsumerWidget {
  const ExpenseRecordsPage({super.key});

  static const Color _indigo = AppColors.primaryIndigo;
  static const Color _yellow = Color(0xFFFBC02D);
  static const Color _lightYellow = Color(0xFFFFF8E1);
  static const Color _darkText = Color(0xFF263238);
  static const Color _greyText = Color(0xFF757B91);

  static final _money = NumberFormat('#,##0.00');

  Future<void> _pickMonth(BuildContext context, WidgetRef ref) async {
    final current = ref.read(selectedMonthProvider);
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2020),
      lastDate: DateTime(DateTime.now().year + 1, 12, 31),
      helpText: 'Pick any day in the month',
    );
    if (picked != null) ref.read(selectedMonthProvider.notifier).set(picked);
  }

  // ---------------- build ----------------

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = ref.watch(selectedMonthProvider);
    final expenses = ref.watch(expensesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Business Expenses',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          _MonthBar(
            month: month,
            onPrev: () => ref
                .read(selectedMonthProvider.notifier)
                .set(DateTime(month.year, month.month - 1)),
            onNext: () => ref
                .read(selectedMonthProvider.notifier)
                .set(DateTime(month.year, month.month + 1)),
            onTapLabel: () => _pickMonth(context, ref),
          ),
          Expanded(
            child: expenses.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) =>
                  _ErrorView(onRetry: () => ref.invalidate(expensesProvider)),
              data: (list) => RefreshIndicator(
                onRefresh: () async => ref.refresh(expensesProvider.future),
                child: _buildList(context, list),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildList(BuildContext context, List<Expense> list) {
    if (list.isEmpty) {
      // ListView so pull-to-refresh still works on the empty state.
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          SizedBox(height: 120),
          Icon(Icons.receipt_long_outlined, size: 64, color: _greyText),
          SizedBox(height: 12),
          Center(
            child: Text(
              'No expenses recorded for this month',
              style: TextStyle(color: _greyText, fontSize: 15),
            ),
          ),
        ],
      );
    }

    final total = list.fold<double>(0, (sum, e) => sum + e.amount);

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: list.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) return _SummaryCard(total: total, count: list.length);
        return _ExpenseTile(expense: list[i - 1]);
      },
    );
  }
}

// ======================= small widgets =======================

class _MonthBar extends StatelessWidget {
  const _MonthBar({
    required this.month,
    required this.onPrev,
    required this.onNext,
    required this.onTapLabel,
  });

  final DateTime month;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback onTapLabel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            onPressed: onPrev,
            icon: const Icon(
              Icons.chevron_left,
              color: AppColors.primaryIndigo,
            ),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onTapLabel,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Text(
                DateFormat('MMMM yyyy').format(month),
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: ExpenseRecordsPage._darkText,
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: onNext,
            icon: const Icon(
              Icons.chevron_right,
              color: AppColors.primaryIndigo,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.total, required this.count});

  final double total;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: ExpenseRecordsPage._indigo,
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 12, top: 4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Total expenses',
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'RM ${ExpenseRecordsPage._money.format(total)}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: ExpenseRecordsPage._yellow,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '$count record${count == 1 ? '' : 's'}',
                style: const TextStyle(
                  color: ExpenseRecordsPage._indigo,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExpenseTile extends StatelessWidget {
  const _ExpenseTile({required this.expense});

  final Expense expense;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => showExpenseDetails(context, expense),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: ExpenseRecordsPage._lightYellow,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  expense.type.icon,
                  color: ExpenseRecordsPage._indigo,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      expense.type.label,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: ExpenseRecordsPage._darkText,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Text(
                          DateFormat('d MMM yyyy').format(expense.date),
                          style: const TextStyle(
                            color: ExpenseRecordsPage._greyText,
                            fontSize: 12,
                          ),
                        ),
                        if (expense.receiptImagePath != null) ...[
                          const SizedBox(width: 8),
                          const Icon(
                            Icons.attach_file,
                            size: 14,
                            color: ExpenseRecordsPage._greyText,
                          ),
                        ],
                        if (expense.entryMethod == EntryMethod.aiScan) ...[
                          const SizedBox(width: 6),
                          const Icon(
                            Icons.auto_awesome,
                            size: 14,
                            color: ExpenseRecordsPage._greyText,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              Text(
                'RM ${ExpenseRecordsPage._money.format(expense.amount)}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: ExpenseRecordsPage._indigo,
                  fontSize: 15,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off,
              size: 48,
              color: ExpenseRecordsPage._greyText,
            ),
            const SizedBox(height: 12),
            const Text(
              'Could not load expenses.\nCheck your internet connection and try again.',
              textAlign: TextAlign.center,
              style: TextStyle(color: ExpenseRecordsPage._greyText),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
