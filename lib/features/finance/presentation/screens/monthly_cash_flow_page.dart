import 'dart:math';

import 'package:housekeeping_management_system/core/themes/app_theme.dart';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;
import 'package:housekeeping_management_system/features/workers/providers/worker_salary_provider.dart';

import 'package:housekeeping_management_system/features/bookings/data/booking.dart';
import 'package:housekeeping_management_system/services/report_exporter.dart';
import 'package:housekeeping_management_system/features/finance/data/cash_flow.dart';
import 'package:housekeeping_management_system/features/finance/providers/cash_flow_providers.dart';

/// FR-14 / FR-15: Monthly Cash Flow – statement, charts, annual summary,
/// PDF download and Excel export.
class MonthlyCashFlowPage extends ConsumerWidget {
  const MonthlyCashFlowPage({super.key});

  static const Color _indigo = AppColors.primaryIndigo;
  static const Color _green = Color(0xFF2E7D32);
  static const Color _red = Color(0xFFC62828);
  static const Color _grey = Color(0xFF757B91);

  static const _palette = <Color>[
    AppColors.primaryIndigo,
    Color(0xFFFBC02D),
    Color(0xFF26A69A),
    Color(0xFFEF5350),
    Color(0xFF7E57C2),
    Color(0xFF1565C0),
    Color(0xFFFF7043),
    Color(0xFF66BB6A),
    Color(0xFF8D6E63),
    Color(0xFF78909C),
  ];

  static String rm(double v) => ReportExporter.rm(v);

  // ------------------------------------------------------------ export
  // Exports Excel with or without receipt photos.
  // Handles PDF statement export separately from Excel export.
  // Exports the Excel workbook with or without receipt photos.
  Future<void> _exportExcel(
    BuildContext context,
    YearData d,
    DateTime month,
    bool annual,
    bool includePhotos,
  ) async {
    // Create a filename based on the selected month or year.
    final tag = annual ? '${month.year}' : DateFormat('yyyy-MM').format(month);

    try {
      // Generate the Excel workbook.
      final bytes = await ReportExporter.buildExcel(
        d,
        month.month,
        annual: annual,
        includePhotos: includePhotos,
      );

      // Share the generated Excel file.
      await ReportExporter.shareBytes(
        fileName: annual ? 'Annual_Cash_Flow_$tag.xlsx' : 'Cash_Flow_$tag.xlsx',
        bytes: bytes,
        mimeType:
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );
    } catch (e) {
      // Check that the page is still mounted before using its context.
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('The Excel file could not be created.')),
      );
    }
  }

  Future<void> _pickMonth(BuildContext context, WidgetRef ref) async {
    final current = ref.read(cashFlowMonthProvider);
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2020),
      lastDate: DateTime(DateTime.now().year + 1, 12, 31),
      helpText: 'Pick any day in the month',
    );
    if (picked != null) ref.read(cashFlowMonthProvider.notifier).set(picked);
  }

  static bool _isToday(DateTime d) {
    final n = DateTime.now();
    return d.year == n.year && d.month == n.month && d.day == n.day;
  }

  Future<void> _pickDay(BuildContext context, WidgetRef ref) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: ref.read(cashFlowDayProvider),
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year, now.month, now.day),
      helpText: 'Pick a day',
    );
    if (picked != null) ref.read(cashFlowDayProvider.notifier).set(picked);
  }

  // Exports the PDF statement according to the selected cash flow mode.
  Future<void> _export(
    BuildContext context,
    YearData d,
    DateTime month,
    bool pdfFile,
    bool annual,
    CashFlowMode mode,
    DateTime day,
  ) async {
    // This method handles PDF export only.
    if (!pdfFile) return;

    // Generate a filename based on the selected reporting period.
    final tag = mode == CashFlowMode.daily
        ? DateFormat('yyyy-MM-dd').format(day)
        : annual
        ? '${month.year}'
        : DateFormat('yyyy-MM').format(month);

    try {
      // Generate the correct PDF based on Daily, Monthly or Annual mode.
      final bytes = await ReportExporter.buildStatementPdf(
        d,
        month.month,
        annual: annual,
        day: mode == CashFlowMode.daily ? day : null,
      );

      // Share the generated PDF using the appropriate filename.
      await ReportExporter.shareBytes(
        fileName: mode == CashFlowMode.daily
            ? 'Daily_Cash_Flow_$tag.pdf'
            : annual
            ? 'Annual_Cash_Flow_$tag.pdf'
            : 'Cash_Flow_$tag.pdf',
        bytes: bytes,
        mimeType: 'application/pdf',
      );
    } catch (e) {
      // Check that the page is still mounted before using its context.
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('The PDF file could not be created.')),
      );
    }
  }

  Future<void> _generateSalaryRows(
    BuildContext context,
    WidgetRef ref,
    DateTime month,
    CashFlowMode mode,
  ) async {
    final generation = ref.read(salaryGenerationInProgressProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);
    var generatedMonths = 0;
    final missingAdvances = <String>[];
    generation.setGenerating(true);

    try {
      final repository = ref.read(cashFlowRepositoryProvider);
      if (mode == CashFlowMode.annual) {
        for (var monthNumber = 1; monthNumber <= 12; monthNumber++) {
          missingAdvances.addAll(
            await repository.generateMonthlySalaries(month.year, monthNumber),
          );
          generatedMonths++;
        }
      } else {
        missingAdvances.addAll(
          await repository.generateMonthlySalaries(month.year, month.month),
        );
        generatedMonths = 1;
      }

      if (!context.mounted) return;
      ref.read(monthlySalaryRevisionProvider.notifier).bump();
      ref.invalidate(cashFlowYearDataProvider);
      final warning = _missingAdvanceWarning(missingAdvances);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            warning.isEmpty
                ? 'Salary records generated. Refreshing cash flow.'
                : warning,
          ),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      if (generatedMonths > 0) {
        ref.read(monthlySalaryRevisionProvider.notifier).bump();
        ref.invalidate(cashFlowYearDataProvider);
      }
      final partialResult = generatedMonths == 0
          ? ''
          : '$generatedMonths month(s) updated before the error. ';
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '$partialResult${_missingAdvanceWarning(missingAdvances)}'
            'Could not generate salaries: $e',
          ),
        ),
      );
    } finally {
      generation.setGenerating(false);
    }
  }

  String _missingAdvanceWarning(List<String> missingAdvances) {
    if (missingAdvances.isEmpty) return '';
    final names = missingAdvances.take(3).join(', ');
    final extraCount = missingAdvances.length - 3;
    final extra = extraCount > 0 ? ' and $extraCount more' : '';
    return 'Warning: ${missingAdvances.length} missing maid advance '
        'record(s) were counted as RM0 ($names$extra).';
  }

  Widget _pendingAdvanceBanner(AsyncValue<List<String>> warnings) {
    return warnings.when(
      loading: () => const SizedBox.shrink(),
      error: (error, _) => Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.red.shade50,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text('Could not check maid advance expenses: $error'),
      ),
      data: (missingAdvances) {
        if (missingAdvances.isEmpty) return const SizedBox.shrink();
        final names = missingAdvances.take(3).join(', ');
        final extraCount = missingAdvances.length - 3;
        final extra = extraCount > 0 ? ' and $extraCount more' : '';
        return Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.amber.shade100,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.warning_amber_rounded, color: Colors.amber.shade900),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Advance expenses are still unconfirmed for '
                  '${missingAdvances.length} maid salary record(s): '
                  '$names$extra. They are counted as RM0 until entered or '
                  'confirmed in Worker Salary.',
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ------------------------------------------------------------ build
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = ref.watch(cashFlowMonthProvider);
    final mode = ref.watch(cashFlowModeProvider);
    final day = ref.watch(cashFlowDayProvider);
    final advanceWarnings = ref.watch(cashFlowMissingAdvanceWarningsProvider);
    final generatingSalaries = ref.watch(salaryGenerationInProgressProvider);
    final annual = mode == CashFlowMode.annual;
    final async = ref.watch(cashFlowYearDataProvider);
    final YearData? data = async.when(
      data: (d) => d,
      loading: () => null,
      error: (_, _) => null,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Monthly Cash Flow',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),

        foregroundColor: Colors.white,
        actions: [
          if (mode != CashFlowMode.daily)
            IconButton(
              tooltip: annual
                  ? 'Refresh salary calculation for this year'
                  : 'Refresh salary calculation for this month',
              onPressed: data == null || generatingSalaries
                  ? null
                  : () => _generateSalaryRows(context, ref, month, mode),
              icon: generatingSalaries
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh),
            ),
          IconButton(
            tooltip: 'Download statement (PDF)',
            // Pass the current mode and selected day to the PDF exporter.
            onPressed: data == null
                ? null
                : () => _export(context, data, month, true, annual, mode, day),
            icon: const Icon(Icons.picture_as_pdf_outlined),
          ),
          IconButton(
            tooltip: 'Export records (Excel)',
            onPressed: data == null
                ? null
                : () => _showExcelExportOptions(context, data, month, annual),
            icon: const Icon(Icons.table_chart_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          _pendingAdvanceBanner(advanceWarnings),
          _ModeToggle(
            mode: mode,
            onChanged: (m) {
              if (m == CashFlowMode.daily) {
                // Opening Daily always starts on today.
                ref.read(cashFlowDayProvider.notifier).set(DateTime.now());
              }
              ref.read(cashFlowModeProvider.notifier).set(m);
            },
          ),
          if (mode == CashFlowMode.daily)
            _DayBar(
              day: day,
              onPrev: () => ref
                  .read(cashFlowDayProvider.notifier)
                  .set(DateTime(day.year, day.month, day.day - 1)),
              onNext: _isToday(day)
                  ? null
                  : () => ref
                        .read(cashFlowDayProvider.notifier)
                        .set(DateTime(day.year, day.month, day.day + 1)),
              onPick: () => _pickDay(context, ref),
              onToday: () =>
                  ref.read(cashFlowDayProvider.notifier).set(DateTime.now()),
            )
          else
            _PeriodBar(
              month: month,
              annual: annual,
              onPrev: () => ref
                  .read(cashFlowMonthProvider.notifier)
                  .set(
                    annual
                        ? DateTime(month.year - 1, month.month)
                        : DateTime(month.year, month.month - 1),
                  ),
              onNext: () => ref
                  .read(cashFlowMonthProvider.notifier)
                  .set(
                    annual
                        ? DateTime(month.year + 1, month.month)
                        : DateTime(month.year, month.month + 1),
                  ),
              onTap: annual ? null : () => _pickMonth(context, ref),
            ),
          Expanded(
            child: async.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) {
                debugPrint('Cash flow load error: $e');
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.cloud_off, size: 48, color: _grey),
                        const SizedBox(height: 12),
                        const Text(
                          'Could not load financial records.\nCheck your internet connection and try again.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: _grey),
                        ),
                        const SizedBox(height: 16),
                        OutlinedButton.icon(
                          onPressed: () =>
                              ref.invalidate(cashFlowYearDataProvider),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                );
              },
              data: (d) => RefreshIndicator(
                onRefresh: () async =>
                    ref.refresh(cashFlowYearDataProvider.future),
                child: _content(d, month, mode, day),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Show the user whether to export Excel with or without receipt photos.
  Future<void> _showExcelExportOptions(
    BuildContext context,
    YearData data,
    DateTime month,
    bool annual,
  ) async {
    final includePhotos = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Export Excel'),
        content: const Text('Would you like to include receipt photos?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Without Photos'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('With Photos'),
          ),
        ],
      ),
    );

    // Stop if the user closes the dialog.
    if (includePhotos == null) return;
    if (!context.mounted) return;

    // Continue with the selected export option.
    await _exportExcel(context, data, month, annual, includePhotos);
  }

  Widget _content(YearData d, DateTime month, CashFlowMode mode, DateTime day) {
    if (mode == CashFlowMode.annual) return _annualContent(d);
    if (mode == CashFlowMode.daily) return _dailyContent(d, day);
    final m = d.months[month.month - 1];
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        if (!m.hasRecords)
          const _Card(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Column(
                children: [
                  Icon(Icons.receipt_long_outlined, size: 40, color: _grey),
                  SizedBox(height: 8),
                  Text(
                    'No financial records are available for this month.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: _grey),
                  ),
                ],
              ),
            ),
          )
        else ...[
          _NetCard(net: m.net),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _MiniStat(
                  label: 'Total Income',
                  value: m.income,
                  color: _green,
                  icon: Icons.south_west_rounded,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MiniStat(
                  label: 'Total Expenses',
                  value: m.expenses,
                  color: _red,
                  icon: Icons.north_east_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _Collapsible(
            title: 'Cash flow statement',
            icon: Icons.receipt_long_outlined,
            child: _StatementCard(m: m),
          ),
          const SizedBox(height: 12),
          _Collapsible(
            title: 'Expense breakdown',
            icon: Icons.pie_chart_outline_rounded,
            child: _PieCard(m: m),
          ),
        ],
        const SizedBox(height: 12),
        _Collapsible(
          title: 'Yearly chart',
          icon: Icons.bar_chart_rounded,
          child: _BarCard(d: d, selectedMonth: month.month),
        ),
      ],
    );
  }

  /// Daily view: ONE day (today by default; the arrows move day by day). Same top cards, then today's lines
  /// (green = income, red = expense).
  Widget _dailyContent(YearData d, DateTime day) {
    final g = d.dayGroup(day);
    final income = g?.income ?? 0;
    final expense = g?.expense ?? 0;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        _NetCard(net: income - expense),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _MiniStat(
                label: 'Total Income',
                value: income,
                color: _green,
                icon: Icons.south_west_rounded,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _MiniStat(
                label: 'Total Expenses',
                value: expense,
                color: _red,
                icon: Icons.north_east_rounded,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _DayList(date: day, group: g),
      ],
    );
  }

  /// Annual view: the whole year in one screen.
  Widget _annualContent(YearData d) {
    final y = d.yearTotals;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        if (!y.hasRecords)
          const _Card(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Column(
                children: [
                  Icon(Icons.receipt_long_outlined, size: 40, color: _grey),
                  SizedBox(height: 8),
                  Text(
                    'No financial records are available for this year.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: _grey),
                  ),
                ],
              ),
            ),
          )
        else ...[
          _NetCard(net: y.net, label: 'Annual Net'),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _MiniStat(
                  label: 'Annual Income',
                  value: y.income,
                  color: _green,
                  icon: Icons.south_west_rounded,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MiniStat(
                  label: 'Annual Expenses',
                  value: y.expenses,
                  color: _red,
                  icon: Icons.north_east_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _Collapsible(
            title: 'Annual cash flow statement',
            icon: Icons.receipt_long_outlined,
            child: _StatementCard(m: y, title: 'Annual Cash Flow Statement'),
          ),
          const SizedBox(height: 12),
          _Collapsible(
            title: 'Expense breakdown',
            icon: Icons.pie_chart_outline_rounded,
            child: _PieCard(m: y),
          ),
        ],
        const SizedBox(height: 12),
        _Collapsible(
          title: 'Yearly chart',
          icon: Icons.bar_chart_rounded,
          child: _BarCard(d: d, selectedMonth: 0),
        ),
        const SizedBox(height: 12),
        _Collapsible(
          title: 'Annual summary · ${d.year}',
          icon: Icons.calendar_month_outlined,
          child: _AnnualCard(d: d),
        ),
      ],
    );
  }
}

// ======================================================= pieces

class _Card extends StatelessWidget {
  const _Card({required this.child, this.title});
  final Widget child;
  final String? title;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      elevation: 1,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title != null) ...[
              Text(
                title!,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: Color(0xFF263238),
                ),
              ),
              const SizedBox(height: 12),
            ],
            child,
          ],
        ),
      ),
    );
  }
}

class _PeriodBar extends StatelessWidget {
  const _PeriodBar({
    required this.month,
    required this.onPrev,
    required this.onNext,
    required this.onTap,
    this.annual = false,
  });
  final DateTime month;
  final bool annual;
  final VoidCallback onPrev, onNext;
  final VoidCallback? onTap;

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
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Text(
                annual
                    ? '${month.year}'
                    : DateFormat('MMMM yyyy').format(month),
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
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

class _NetCard extends StatelessWidget {
  const _NetCard({required this.net, this.label = 'Net Cash Flow'});
  final double net;
  final String label;

  @override
  Widget build(BuildContext context) {
    final profit = net >= 0;
    final color = profit
        ? MonthlyCashFlowPage._green
        : MonthlyCashFlowPage._red;
    return Card(
      color: color,
      elevation: 2,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Icon(
              profit ? Icons.trending_up_rounded : Icons.trending_down_rounded,
              color: Colors.white,
              size: 36,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    profit ? '$label · Profit' : '$label · Deficit',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    MonthlyCashFlowPage.rm(net),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                    ),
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

class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });
  final String label;
  final double value;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  color: MonthlyCashFlowPage._grey,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              MonthlyCashFlowPage.rm(value),
              style: TextStyle(
                color: color,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatementCard extends StatelessWidget {
  const _StatementCard({required this.m, this.title = 'Cash Flow Statement'});
  final MonthTotals m;
  final String title;

  Widget _row(String l, double v, {bool bold = false, Color? color}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            l,
            style: TextStyle(
              fontWeight: bold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
        Text(
          MonthlyCashFlowPage.rm(v),
          style: TextStyle(
            fontWeight: bold ? FontWeight.bold : FontWeight.normal,
            color: color,
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final lines = ReportExporter.expenseLines(m);
    return _Card(
      title: title,
      child: Column(
        children: [
          _row('Service income (paid bookings)', m.income),
          _row(
            'Total Income',
            m.income,
            bold: true,
            color: MonthlyCashFlowPage._green,
          ),
          const Divider(height: 20),
          if (lines.isEmpty) _row('No expenses recorded', 0),
          for (final e in lines) _row(e.key, e.value),
          _row(
            'Total Expenses',
            m.expenses,
            bold: true,
            color: MonthlyCashFlowPage._red,
          ),
          const Divider(height: 20),
          _row(
            m.net >= 0 ? 'Net Profit' : 'Net Deficit',
            m.net,
            bold: true,
            color: m.net >= 0
                ? MonthlyCashFlowPage._green
                : MonthlyCashFlowPage._red,
          ),
        ],
      ),
    );
  }
}

class _PieCard extends StatelessWidget {
  const _PieCard({required this.m});
  final MonthTotals m;

  @override
  Widget build(BuildContext context) {
    final lines = ReportExporter.expenseLines(m);
    final total = m.expenses;
    return _Card(
      title: 'Where the money went',
      child: total <= 0
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text(
                  'No expenses this month.',
                  style: TextStyle(color: MonthlyCashFlowPage._grey),
                ),
              ),
            )
          : Column(
              children: [
                SizedBox(
                  height: 190,
                  child: PieChart(
                    PieChartData(
                      sectionsSpace: 2,
                      centerSpaceRadius: 38,
                      sections: [
                        for (var i = 0; i < lines.length; i++)
                          PieChartSectionData(
                            value: lines[i].value,
                            color:
                                MonthlyCashFlowPage._palette[i %
                                    MonthlyCashFlowPage._palette.length],
                            radius: 50,
                            title: lines[i].value / total >= 0.08
                                ? '${(lines[i].value / total * 100).round()}%'
                                : '',
                            titleStyle: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 14,
                  runSpacing: 6,
                  children: [
                    for (var i = 0; i < lines.length; i++)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color:
                                  MonthlyCashFlowPage._palette[i %
                                      MonthlyCashFlowPage._palette.length],
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${lines[i].key}  ${(lines[i].value / total * 100).toStringAsFixed(1)}%',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ),
    );
  }
}

class _BarCard extends StatelessWidget {
  const _BarCard({required this.d, required this.selectedMonth});
  final YearData d;
  final int selectedMonth;

  static const _letters = [
    'J',
    'F',
    'M',
    'A',
    'M',
    'J',
    'J',
    'A',
    'S',
    'O',
    'N',
    'D',
  ];

  @override
  Widget build(BuildContext context) {
    var maxY = 0.0;
    for (final m in d.months) {
      maxY = max(maxY, max(m.income, m.expenses));
    }
    maxY = maxY <= 0 ? 100 : maxY * 1.2;

    return _Card(
      title: 'Monthly income vs expenses · ${d.year}',
      child: Column(
        children: [
          SizedBox(
            height: 220,
            child: BarChart(
              BarChartData(
                maxY: maxY,
                alignment: BarChartAlignment.spaceAround,
                borderData: FlBorderData(show: false),
                gridData: FlGridData(
                  drawVerticalLine: false,
                  horizontalInterval: maxY / 4,
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 42,
                      interval: maxY / 4,
                      getTitlesWidget: (v, meta) => Text(
                        NumberFormat.compact().format(v),
                        style: const TextStyle(fontSize: 10),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 24,
                      getTitlesWidget: (v, meta) {
                        final i = v.toInt();
                        if (i < 0 || i > 11) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            _letters[i],
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: i + 1 == selectedMonth
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              color: i + 1 == selectedMonth
                                  ? MonthlyCashFlowPage._indigo
                                  : MonthlyCashFlowPage._grey,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: [
                  for (var i = 0; i < 12; i++)
                    BarChartGroupData(
                      x: i,
                      barsSpace: 2,
                      barRods: [
                        BarChartRodData(
                          toY: d.months[i].income,
                          color: MonthlyCashFlowPage._green,
                          width: 6,
                          borderRadius: BorderRadius.circular(2),
                        ),
                        BarChartRodData(
                          toY: d.months[i].expenses,
                          color: MonthlyCashFlowPage._red,
                          width: 6,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _Dot(color: MonthlyCashFlowPage._green, label: 'Income'),
              SizedBox(width: 18),
              _Dot(color: MonthlyCashFlowPage._red, label: 'Expenses'),
            ],
          ),
        ],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 6),
      Text(label, style: const TextStyle(fontSize: 12)),
    ],
  );
}

class _AnnualCard extends StatelessWidget {
  const _AnnualCard({required this.d});
  final YearData d;

  Widget _row(String l, String v, {bool bold = false, Color? color}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            l,
            style: TextStyle(
              fontWeight: bold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
        Text(
          v,
          style: TextStyle(
            fontWeight: bold ? FontWeight.bold : FontWeight.normal,
            color: color,
          ),
        ),
      ],
    ),
  );

  String _monthLine(int? i) {
    if (i == null) return '-';
    return '${DateFormat('MMMM').format(DateTime(d.year, i + 1))}  '
        '(${MonthlyCashFlowPage.rm(d.months[i].net)})';
  }

  @override
  Widget build(BuildContext context) {
    final net = d.annualNet;
    final good = net >= 0;
    return _Card(
      title: 'Annual Summary · ${d.year}',
      child: Column(
        children: [
          _row('Annual income', MonthlyCashFlowPage.rm(d.annualIncome)),
          _row('Annual expenses', MonthlyCashFlowPage.rm(d.annualExpenses)),
          const Divider(height: 20),
          _row(
            good ? 'Annual net profit' : 'Annual net deficit',
            MonthlyCashFlowPage.rm(net),
            bold: true,
            color: good ? MonthlyCashFlowPage._green : MonthlyCashFlowPage._red,
          ),
          const Divider(height: 20),
          _row('Average monthly net', MonthlyCashFlowPage.rm(d.averageNet)),
          _row('Best month', _monthLine(d.bestMonth)),
          _row('Weakest month', _monthLine(d.worstMonth)),
          _row('Months with records', '${d.activeMonths.length} of 12'),
        ],
      ),
    );
  }
}

/// [Daily | Monthly | Annual] switch.
class _ModeToggle extends StatelessWidget {
  const _ModeToggle({required this.mode, required this.onChanged});

  final CashFlowMode mode;
  final ValueChanged<CashFlowMode> onChanged;

  Widget _seg(String label, CashFlowMode value) {
    final selected = mode == value;
    return Expanded(
      child: GestureDetector(
        onTap: () => onChanged(value),
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? MonthlyCashFlowPage._indigo : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : MonthlyCashFlowPage._indigo,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: const Color(0xFFE8EAF6),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            _seg('Daily', CashFlowMode.daily),
            _seg('Monthly', CashFlowMode.monthly),
            _seg('Annual', CashFlowMode.annual),
          ],
        ),
      ),
    );
  }
}

/// Top bar of the Daily view: previous day / date / next day.
class _DayBar extends StatelessWidget {
  const _DayBar({
    required this.day,
    required this.onPrev,
    required this.onNext,
    required this.onPick,
    required this.onToday,
  });

  final DateTime day;
  final VoidCallback onPrev;
  final VoidCallback? onNext; // null = already on today
  final VoidCallback onPick;
  final VoidCallback onToday;

  bool get _isToday {
    final n = DateTime.now();
    return day.year == n.year && day.month == n.month && day.day == n.day;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                tooltip: 'Previous day',
                onPressed: onPrev,
                icon: const Icon(
                  Icons.chevron_left,
                  color: AppColors.primaryIndigo,
                ),
              ),
              Flexible(
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: onPick,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    child: Text(
                      '${_isToday ? 'Today · ' : ''}${DateFormat('EEE, d MMM yyyy').format(day)}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Next day',
                onPressed: onNext,
                icon: const Icon(
                  Icons.chevron_right,
                  color: AppColors.primaryIndigo,
                ),
              ),
            ],
          ),
          if (!_isToday)
            TextButton.icon(
              onPressed: onToday,
              icon: const Icon(Icons.today_rounded, size: 18),
              label: const Text('Back to today'),
            ),
        ],
      ),
    );
  }
}

/// The chosen day's lines: green = income, red = expense.
class _DayList extends StatelessWidget {
  const _DayList({required this.date, required this.group});

  final DateTime date;
  final DayGroup? group;

  @override
  Widget build(BuildContext context) {
    final g = group;
    final now = DateTime.now();
    final isToday =
        date.year == now.year && date.month == now.month && date.day == now.day;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            isToday
                ? "Today's income & expenses"
                : 'Income & expenses · ${DateFormat('d MMM').format(date)}',
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 15,
              color: Color(0xFF263238),
            ),
          ),
        ),
        if (g == null || g.entries.isEmpty)
          _Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: Text(
                  isToday
                      ? 'No transactions recorded today.'
                      : 'No transactions recorded on this day.',
                  style: const TextStyle(color: MonthlyCashFlowPage._grey),
                ),
              ),
            ),
          )
        else
          _DayCard(
            title: DateFormat('EEE, d MMM').format(date),
            net: g.net,
            lines: [
              for (final e in g.entries)
                _Line(
                  label: e.label,
                  sub: e.sub,
                  amount: e.amount,
                  isIncome: e.isIncome,
                  paymentId: e.paymentId,
                  expense: e.expense,
                ),
            ],
          ),
      ],
    );
  }
}

class _Line {
  const _Line({
    required this.label,
    required this.amount,
    required this.isIncome,
    this.sub,
    this.paymentId,
    this.expense,
  });

  final String label;
  final String? sub;
  final double amount;
  final bool isIncome;
  final int? paymentId;
  final ExpenseRow? expense;
}

class _DayCard extends StatelessWidget {
  const _DayCard({required this.title, required this.net, required this.lines});

  final String title;
  final double net;
  final List<_Line> lines;

  static final _money = NumberFormat('#,##0.00');

  @override
  Widget build(BuildContext context) {
    final good = net >= 0;
    return Card(
      color: Colors.white,
      elevation: 1,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF263238),
                    ),
                  ),
                ),
                Text(
                  '${good ? '+' : '-'}RM ${_money.format(net.abs())}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: good
                        ? MonthlyCashFlowPage._green
                        : MonthlyCashFlowPage._red,
                  ),
                ),
              ],
            ),
            const Divider(height: 16),
            for (final l in lines)
              InkWell(
                borderRadius: BorderRadius.circular(8),
                // Open Payment Details or Expense Details depending on the entry type.
                onTap: l.isIncome
                    ? (l.paymentId == null
                          ? null
                          : () => _showPaymentDetails(context, l.paymentId!))
                    : (l.expense == null
                          ? null
                          : () => _showExpenseDetails(context, l.expense!)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Container(
                        width: 4,
                        height: 34,
                        decoration: BoxDecoration(
                          color: l.isIncome
                              ? MonthlyCashFlowPage._green
                              : MonthlyCashFlowPage._red,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l.label,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (l.sub != null)
                              Text(
                                l.sub!,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: MonthlyCashFlowPage._grey,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Text(
                        '${l.isIncome ? '+' : '-'}RM ${_money.format(l.amount)}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: l.isIncome
                              ? MonthlyCashFlowPage._green
                              : MonthlyCashFlowPage._red,
                        ),
                      ),
                      // Show an arrow for clickable income and expense records.
                      if (l.paymentId != null || l.expense != null)
                        const Icon(
                          Icons.chevron_right,
                          size: 18,
                          color: MonthlyCashFlowPage._grey,
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Annual view: Jan-Dec table with income, expenses and net per month.
// Opens the Payment Details bottom sheet.
void _showPaymentDetails(BuildContext context, int paymentId) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _PaymentDetailsSheet(paymentId: paymentId),
  );
}

// ---------------------------------------------------------------------------
// Tap a payment in the Daily list -> its details (read straight from the
// Booking table; Customer and Payment come with it through the foreign keys).
// ---------------------------------------------------------------------------
// Opens the Expense Details bottom sheet.
void _showExpenseDetails(BuildContext context, ExpenseRow expense) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _ExpenseDetailsSheet(expense: expense),
  );
}

// Displays the complete information of one expense record.
class _ExpenseDetailsSheet extends StatelessWidget {
  const _ExpenseDetailsSheet({required this.expense});

  final ExpenseRow expense;

  static final _money = NumberFormat('#,##0.00');

  // Reusable row for displaying expense information.
  Widget _row(String label, String? value) {
    final displayValue = value == null || value.trim().isEmpty
        ? '-'
        : value.trim();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 125,
            child: Text(
              label,
              style: const TextStyle(color: MonthlyCashFlowPage._grey),
            ),
          ),
          Expanded(
            child: Text(
              displayValue,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final receiptImage = expense.receiptImage?.trim();

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Sheet heading.
            Row(
              children: [
                const Icon(
                  Icons.receipt_long_rounded,
                  color: AppColors.primaryIndigo,
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Expense Details',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Expense amount and category.
            Text(
              'RM ${_money.format(expense.amount)}',
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: MonthlyCashFlowPage._red,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              expense.typeLabel,
              style: const TextStyle(color: MonthlyCashFlowPage._grey),
            ),

            const Divider(height: 28),

            // Expense information.
            _row('Expense ID', '#${expense.id}'),
            _row('Date', DateFormat('d MMMM yyyy').format(expense.date)),
            _row('Expense Type', expense.typeLabel),
            _row('Entry Method', expense.entryMethod),
            _row('Receipt Number', expense.receiptNumber),
            _row('Description', expense.description),

            const SizedBox(height: 18),

            // Receipt image preview.
            const Text(
              'Receipt Image',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),

            if (receiptImage == null || receiptImage.isEmpty)
              const Text(
                'No receipt image available.',
                style: TextStyle(color: MonthlyCashFlowPage._grey),
              )
            else if (receiptImage.startsWith('http://') ||
                receiptImage.startsWith('https://'))
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  receiptImage,
                  width: double.infinity,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) =>
                      const Text('Unable to load receipt image.'),
                ),
              )
            else
              const Text(
                'Ms Voon, please note that all images will be deleted every two years. Therefore, kindly download the annual Excel file and save all associated images for long-term storage.',
                style: TextStyle(color: MonthlyCashFlowPage._grey),
              ),
          ],
        ),
      ),
    );
  }
}

class _PaymentDetailsSheet extends StatefulWidget {
  const _PaymentDetailsSheet({required this.paymentId});

  final int paymentId;

  @override
  State<_PaymentDetailsSheet> createState() => _PaymentDetailsSheetState();
}

class _PaymentDetailsSheetState extends State<_PaymentDetailsSheet> {
  static final _money = NumberFormat('#,##0.00');

  late Future<List<Map<String, dynamic>>> _future = _load();

  Future<List<Map<String, dynamic>>> _load() async {
    final rows = await Supabase.instance.client
        .from('Booking')
        .select('''
          *,
          Customer ( Customer_Name, Customer_Phone ),
          Payment ( Payment_Status, Payment_Method, Payment_Date ),
          Assignment ( Worker_ID, Worker ( Worker_Name ) )
        ''')
        .eq('Payment_ID', widget.paymentId)
        .order('Service_Date');
    return List<Map<String, dynamic>>.from(rows);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const SizedBox(
                height: 200,
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (snap.hasError) {
              return SizedBox(
                height: 200,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Could not load the payment details.'),
                      TextButton(
                        onPressed: () => setState(() => _future = _load()),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              );
            }
            return _content(snap.data ?? const []);
          },
        ),
      ),
    );
  }

  Widget _content(List<Map<String, dynamic>> rows) {
    if (rows.isEmpty) {
      return const SizedBox(
        height: 160,
        child: Center(child: Text('No bookings found for this payment.')),
      );
    }

    final bookings = rows.map(Booking.fromMap).toList();
    final pay = rows.first['Payment'] is Map
        ? rows.first['Payment'] as Map
        : const {};

    final status = pay['Payment_Status']?.toString() ?? '-';
    final method = pay['Payment_Method']?.toString();
    final payDate = DateTime.tryParse('${pay['Payment_Date']}');
    final paid = status == 'Paid';
    final statusColor = paid
        ? MonthlyCashFlowPage._green
        : Colors.orange.shade800;

    final customers = bookings
        .map((b) => b.customerName)
        .where((n) => n.isNotEmpty)
        .toSet()
        .join(', ');
    final total = bookings.fold<double>(0, (s, b) => s + b.servicePrice);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.receipt_long_rounded,
                color: AppColors.primaryIndigo,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  customers.isEmpty ? 'Payment Details' : customers,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  status,
                  style: TextStyle(
                    color: statusColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _row('Customer', customers.isEmpty ? '-' : customers),
          _row(
            'Payment date',
            payDate == null ? '-' : DateFormat('d MMMM yyyy').format(payDate),
          ),
          _row(
            'Payment method',
            (method == null || method.trim().isEmpty) ? '-' : method.trim(),
          ),
          _row('Total', 'RM ${_money.format(total)}', bold: true),
          const SizedBox(height: 14),
          Text(
            bookings.length == 1 ? 'Booking' : 'Bookings (${bookings.length})',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          const SizedBox(height: 8),
          for (final b in bookings) _bookingCard(b),
        ],
      ),
    );
  }

  Widget _bookingCard(Booking b) {
    final date = DateFormat('EEE, d MMM yyyy').format(b.serviceDate);
    final time = _shortTime(b.serviceTime);
    final notes = b.additionalNotes?.trim() ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Booking #${b.bookingId}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              Text(
                'RM ${_money.format(b.servicePrice)}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: MonthlyCashFlowPage._green,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          _line(
            Icons.person_outline,
            b.customerPhone.isEmpty
                ? b.customerName
                : '${b.customerName} · ${b.customerPhone}',
          ),
          _line(Icons.event_outlined, time.isEmpty ? date : '$date · $time'),
          if (b.serviceAddress.isNotEmpty)
            _line(Icons.location_on_outlined, b.serviceAddress),
          _line(Icons.groups_outlined, b.workerNamesDisplay),
          if (notes.isNotEmpty) _line(Icons.notes_outlined, notes),
        ],
      ),
    );
  }

  Widget _line(IconData icon, String text) => Padding(
    padding: const EdgeInsets.only(top: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: AppColors.primaryIndigo),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
      ],
    ),
  );

  Widget _row(String label, String value, {bool bold = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: Text(
            label,
            style: const TextStyle(color: MonthlyCashFlowPage._grey),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontWeight: bold ? FontWeight.bold : FontWeight.w500,
            ),
          ),
        ),
      ],
    ),
  );

  /// "14:30:00" -> "14:30"
  static String _shortTime(String t) {
    final m = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(t.trim());
    return m == null ? t.trim() : '${m.group(1)}:${m.group(2)}';
  }
}

// ======================================================= collapsible sections

/// A section header the user taps to open or close. Closed by default, so the
/// page stays short; the content is only built into view when opened.
class _Collapsible extends StatefulWidget {
  const _Collapsible({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  State<_Collapsible> createState() => _CollapsibleState();
}

class _CollapsibleState extends State<_Collapsible> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [
              BoxShadow(
                color: Color(0x14000000),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => setState(() => _open = !_open),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
                    child: Row(
                      children: [
                        Icon(
                          widget.icon,
                          size: 20,
                          color: AppColors.primaryIndigo,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            widget.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: AppColors.primaryIndigo,
                            ),
                          ),
                        ),
                        AnimatedRotation(
                          turns: _open ? 0.5 : 0,
                          duration: const Duration(milliseconds: 200),
                          child: const Icon(
                            Icons.expand_more_rounded,
                            color: MonthlyCashFlowPage._grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeInOut,
          alignment: Alignment.topCenter,
          child: _open
              ? Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: widget.child,
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}
