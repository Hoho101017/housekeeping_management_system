import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:housekeeping_management_system/features/finance/data/cash_flow.dart';
import 'package:housekeeping_management_system/features/finance/data/cash_flow_columns.dart';
import 'package:housekeeping_management_system/features/finance/data/expense_columns.dart';
import 'package:housekeeping_management_system/features/finance/data/expense_type.dart';

typedef _Row = Map<String, dynamic>;

class _MissingMaidAdvance {
  const _MissingMaidAdvance({
    required this.workerId,
    required this.workerName,
    required this.salaryId,
    required this.year,
    required this.month,
  });

  final int workerId;
  final String workerName;
  final String salaryId;
  final int year;
  final int month;

  String get label => '$workerName ($year-${month.toString().padLeft(2, '0')})';
}

/// Reads income, expenses and salaries for a whole year, then totals them
/// per month in the app (fine for a small business' data volume).
class CashFlowRepository {
  CashFlowRepository(this._client);

  final SupabaseClient _client;

  Future<List<String>> getMissingMaidAdvanceWarnings(
    int year,
    int month,
  ) async {
    final missing = await _findMissingMaidAdvances(year, month);
    return missing.map((record) => record.label).toList();
  }

  Future<List<String>> generateMonthlySalaries(int year, int month) async {
    final missing = await _findMissingMaidAdvances(year, month);
    final temporarilyUpdated = <_MissingMaidAdvance>[];

    try {
      for (final record in missing) {
        final existing = await _client
            .from(CashFlowColumns.salaryTable)
            .select(CashFlowColumns.salaryId)
            .eq(CashFlowColumns.salaryWorker, record.workerId)
            .eq(CashFlowColumns.salaryYear, year)
            .eq(CashFlowColumns.salaryMonth, '$month')
            .maybeSingle();

        if (existing == null) {
          await _client.from(CashFlowColumns.salaryTable).insert({
            CashFlowColumns.salaryId: record.salaryId,
            CashFlowColumns.salaryWorker: record.workerId,
            CashFlowColumns.salaryJobs: null,
            CashFlowColumns.salaryTotal: null,
            CashFlowColumns.salaryMonth: '$month',
            CashFlowColumns.salaryYear: year,
            'Gross_Salary': null,
            'Hostel_Fee': 80,
            'Advance_Expenses': 0,
            'Hourly_Rate': 8.75,
            'Daily_Rate': null,
          });
        } else {
          await _client
              .from(CashFlowColumns.salaryTable)
              .update({'Advance_Expenses': 0})
              .eq(CashFlowColumns.salaryId, existing[CashFlowColumns.salaryId]);
        }
        temporarilyUpdated.add(record);
      }

      await _client.rpc(
        'generate_monthly_salaries',
        params: {'p_year': year, 'p_month': month},
      );
    } finally {
      await Future.wait(
        temporarilyUpdated.map(
          (record) => _client
              .from(CashFlowColumns.salaryTable)
              .update({'Advance_Expenses': null})
              .eq(CashFlowColumns.salaryId, record.salaryId)
              .eq('Advance_Expenses', 0),
        ),
      );
    }

    return missing.map((record) => record.label).toList();
  }

  Future<List<_MissingMaidAdvance>> _findMissingMaidAdvances(
    int year,
    int month,
  ) async {
    final start = DateTime(year, month, 1).toIso8601String().substring(0, 10);
    final end = DateTime(year, month + 1, 1).toIso8601String().substring(0, 10);
    final today = DateTime.now().toIso8601String().substring(0, 10);

    final maidRows = await _client
        .from('Worker')
        .select('Worker_ID, Worker_Name')
        .eq('Worker_Type', 'Maid');
    final maidNames = <int, String>{
      for (final row in maidRows)
        (row['Worker_ID'] as num).toInt():
            row['Worker_Name']?.toString() ?? 'Maid',
    };

    if (maidNames.isEmpty) return [];

    final maidIds = maidNames.keys.toList();
    final salaryRows = await _paged(
      (from, to) => _client
          .from(CashFlowColumns.salaryTable)
          .select(
            '${CashFlowColumns.salaryId}, '
            '${CashFlowColumns.salaryWorker}, Advance_Expenses',
          )
          .eq(CashFlowColumns.salaryYear, year)
          .eq(CashFlowColumns.salaryMonth, '$month')
          .inFilter(CashFlowColumns.salaryWorker, maidIds)
          .order(CashFlowColumns.salaryId)
          .range(from, to),
    );
    final rowsByWorker = <int, List<_Row>>{};
    for (final row in salaryRows) {
      final workerId = (row[CashFlowColumns.salaryWorker] as num).toInt();
      rowsByWorker.putIfAbsent(workerId, () => []).add(row);
    }

    final missing = <_MissingMaidAdvance>[];
    for (final entry in rowsByWorker.entries) {
      if (entry.value.length > 1) {
        throw StateError(
          'Multiple monthly salary rows exist for worker ${entry.key}, '
          '$year-$month.',
        );
      }

      final row = entry.value.single;
      if (row['Advance_Expenses'] == null) {
        missing.add(
          _MissingMaidAdvance(
            workerId: entry.key,
            workerName: maidNames[entry.key] ?? 'Maid',
            salaryId: row[CashFlowColumns.salaryId].toString(),
            year: year,
            month: month,
          ),
        );
      }
    }

    final completedBookings = await _paged(
      (from, to) => _client
          .from(CashFlowColumns.bookingTable)
          .select(CashFlowColumns.bookingId)
          .gte(CashFlowColumns.serviceDate, start)
          .lt(CashFlowColumns.serviceDate, end)
          .lte(CashFlowColumns.serviceDate, today)
          .order(CashFlowColumns.bookingId)
          .range(from, to),
    );
    final maidIdsWithWork = <int>{};
    const batchSize = 150;
    if (completedBookings.isNotEmpty) {
      final bookingIds = completedBookings
          .map((row) => (row[CashFlowColumns.bookingId] as num).toInt())
          .toList();
      for (var i = 0; i < bookingIds.length; i += batchSize) {
        final batch = bookingIds.sublist(
          i,
          min(i + batchSize, bookingIds.length),
        );
        final assignments = await _paged(
          (from, to) => _client
              .from('Assignment')
              .select('Worker_ID')
              .inFilter('Booking_ID', batch)
              .inFilter('Worker_ID', maidIds)
              .order('Worker_ID')
              .range(from, to),
        );
        maidIdsWithWork.addAll(
          assignments.map((row) => (row['Worker_ID'] as num).toInt()),
        );
      }
    }
    for (final workerId in maidIdsWithWork) {
      if (rowsByWorker.containsKey(workerId)) continue;
      missing.add(
        _MissingMaidAdvance(
          workerId: workerId,
          workerName: maidNames[workerId] ?? 'Maid',
          salaryId:
              'worker-$workerId-$year-${month.toString().padLeft(2, '0')}',
          year: year,
          month: month,
        ),
      );
    }

    return missing;
  }

  Future<YearData> fetchYear(int year) async {
    final start = '$year-01-01';
    final end = '${year + 1}-01-01';

    final income = await _income(start, end);
    final expenses = await _expenses(start, end);
    final salaries = await _salaries(year);

    final months = List.generate(12, (_) => MonthTotals());

    for (final r in income) {
      final m = months[r.date.month - 1];
      m.income += r.amount;
      m.hasRecords = true;
    }
    for (final r in expenses.rows) {
      final m = months[r.date.month - 1];
      m.businessExpenses += r.amount;
      m.hasRecords = true;
    }
    for (final e in expenses.typed) {
      final m = months[e.date.month - 1];
      if (e.type != null) {
        m.byType[e.type!] = (m.byType[e.type!] ?? 0) + e.amount;
      }
    }
    for (final s in salaries) {
      if (s.month < 1 || s.month > 12) continue;
      final m = months[s.month - 1];
      m.salary += s.total;
      m.hasRecords = true;
    }

    return YearData(
      year: year,
      months: months,
      income: income,
      expenses: expenses.rows,
      salaries: salaries,
    );
  }

  // ---------------------------------------------------------------
  // Supabase returns at most 1000 rows per request -> read page by page.
  // ---------------------------------------------------------------
  Future<List<_Row>> _paged(
    Future<List<_Row>> Function(int from, int to) page,
  ) async {
    const step = 1000;
    final out = <_Row>[];
    var from = 0;
    while (true) {
      final rows = await page(from, from + step - 1);
      out.addAll(rows);
      if (rows.length < step) break;
      from += step;
    }
    return out;
  }

  // ---------------- income ----------------
  Future<List<IncomeRow>> _income(String start, String end) async {
    // Define the payment ID column.
    const c = CashFlowColumns.paymentId;

    // Fetch all paid payments within the selected year.
    final payments = await _paged(
      (from, to) => _client
          .from(CashFlowColumns.paymentTable)
          .select(
            '${CashFlowColumns.paymentId}, '
            '${CashFlowColumns.paymentDate}',
          )
          .eq(CashFlowColumns.paymentStatus, CashFlowColumns.paidValue)
          .gte(CashFlowColumns.paymentDate, start)
          .lt(CashFlowColumns.paymentDate, end)
          .order(c)
          .range(from, to),
    );

    // Return an empty list if there are no paid payments.
    if (payments.isEmpty) return [];

    // Create a map to store payment dates using payment IDs.
    final dateById = <int, DateTime>{
      for (final p in payments)
        (p[CashFlowColumns.paymentId] as num).toInt(): DateTime.parse(
          p[CashFlowColumns.paymentDate] as String,
        ),
    };

    // Get all payment IDs.
    final ids = dateById.keys.toList();

    // Store the final income records.
    final rows = <IncomeRow>[];

    // Query bookings in batches of 150 payment IDs.
    for (var i = 0; i < ids.length; i += 150) {
      final chunk = ids.sublist(i, min(i + 150, ids.length));

      // Fetch booking details and the related customer name.
      final bookings = await _client
          .from(CashFlowColumns.bookingTable)
          .select('''
      ${CashFlowColumns.bookingPaymentId},
      ${CashFlowColumns.servicePrice},
      Customer!Booking_Customer_ID_fkey(
        Customer_Name
      )
    ''')
          .inFilter(CashFlowColumns.bookingPaymentId, chunk);

      // Process each booking record.
      // Process each booking record.
      for (final booking in bookings) {
        // Get the payment ID linked to this booking.
        final paymentId = (booking[CashFlowColumns.bookingPaymentId] as num)
            .toInt();

        // Get the payment date from the payment records.
        final paymentDate = dateById[paymentId];

        // Skip records if the payment date cannot be found.
        if (paymentDate == null) continue;

        // Get the service price for this booking.
        final rawPrice = booking[CashFlowColumns.servicePrice];

        final amount = (rawPrice as num?)?.toDouble() ?? 0.0;

        // Get the related Customer information.
        final customer = booking['Customer'];

        // Extract the customer name.
        String customerName = 'Customer';

        if (customer is Map<String, dynamic>) {
          customerName = customer['Customer_Name']?.toString() ?? 'Customer';
        } else if (customer is List && customer.isNotEmpty) {
          final firstCustomer = customer.first;

          if (firstCustomer is Map) {
            customerName =
                firstCustomer['Customer_Name']?.toString() ?? 'Customer';
          }
        }

        // Create an income record for this booking.
        rows.add(
          IncomeRow(
            paymentId: paymentId,
            date: paymentDate,
            amount: amount,
            customerName: customerName,
          ),
        );
      }
    }

    return rows;
  }

  // ---------------- business expenses ----------------
  Future<({List<ExpenseRow> rows, List<_TypedExpense> typed})> _expenses(
    String start,
    String end,
  ) async {
    final data = await _paged(
      (from, to) => _client
          .from(ExpenseColumns.table)
          // Fetch expense records, including description and receipt information.
          .select(
            '${ExpenseColumns.id}, '
            '${ExpenseColumns.date}, '
            '${ExpenseColumns.type}, '
            '${ExpenseColumns.amount}, '
            '${ExpenseColumns.receiptNum}, '
            '${ExpenseColumns.description}, '
            '${ExpenseColumns.entryMethod}, '
            '${ExpenseColumns.receiptImage}',
          )
          .gte(ExpenseColumns.date, start)
          .lt(ExpenseColumns.date, end)
          .order(ExpenseColumns.id)
          .range(from, to),
    );

    final rows = <ExpenseRow>[];
    final typed = <_TypedExpense>[];
    for (final r in data) {
      final date = DateTime.parse(r[ExpenseColumns.date] as String);
      final amount = (r[ExpenseColumns.amount] as num).toDouble();
      final rawType = r[ExpenseColumns.type] as String?;
      final type = ExpenseType.fromDb(rawType); // your team's ExpenseType
      // Create an expense row with all details needed by the Cash Flow page.
      rows.add(
        ExpenseRow(
          id: (r[ExpenseColumns.id] as num).toInt(),
          date: date,
          typeLabel: type?.label ?? rawType ?? 'Others',
          amount: amount,
          receiptNumber: r[ExpenseColumns.receiptNum] as String?,
          entryMethod: r[ExpenseColumns.entryMethod] as String?,
          description: r[ExpenseColumns.description] as String?,
          receiptImage: r[ExpenseColumns.receiptImage] as String?,
        ),
      );
      typed.add(_TypedExpense(date, type, amount));
    }
    return (rows: rows, typed: typed);
  }

  // ---------------- salaries ----------------
  Future<List<SalaryRow>> _salaries(int year) async {
    final data = await _paged(
      (from, to) => _client
          .from(CashFlowColumns.salaryTable)
          .select(
            '${CashFlowColumns.salaryId}, ${CashFlowColumns.salaryWorker}, '
            '${CashFlowColumns.salaryJobs}, ${CashFlowColumns.salaryTotal}, '
            '${CashFlowColumns.salaryMonth}',
          )
          .eq(CashFlowColumns.salaryYear, year)
          .order(CashFlowColumns.salaryId)
          .range(from, to),
    );

    return [
      for (final r in data)
        SalaryRow(
          month: int.tryParse('${r[CashFlowColumns.salaryMonth]}') ?? 0,
          workerId: (r[CashFlowColumns.salaryWorker] as num).toInt(),
          jobs: (r[CashFlowColumns.salaryJobs] as num?)?.toInt() ?? 0,
          total: (r[CashFlowColumns.salaryTotal] as num?)?.toDouble() ?? 0,
        ),
    ];
  }
}

class _TypedExpense {
  const _TypedExpense(this.date, this.type, this.amount);
  final DateTime date;
  final ExpenseType? type;
  final double amount;
}
