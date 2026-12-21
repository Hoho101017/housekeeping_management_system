import 'package:supabase_flutter/supabase_flutter.dart';

enum WorkerType { maid, driver }

class WorkerOption {
  final int id;
  final String name;
  final WorkerType type;
  const WorkerOption({
    required this.id,
    required this.name,
    required this.type,
  });
}

class MonthlySalaryInputs {
  final double? dailyRate;
  final double? advanceExpenses;

  const MonthlySalaryInputs({this.dailyRate, this.advanceExpenses});
}

/// One completed job assigned to a worker.
class JobRecord {
  final int bookingId;
  final DateTime serviceDate;
  final double? hours; // Assignment_Hours is nullable
  const JobRecord({
    required this.bookingId,
    required this.serviceDate,
    this.hours,
  });
}

class WorkerSalaryRepository {
  WorkerSalaryRepository(this._client);
  final SupabaseClient _client;

  String _d(DateTime d) => d.toIso8601String().substring(0, 10);

  Future<MonthlySalaryInputs?> getMonthlySalaryInputs(
    int workerId,
    int month,
    int year,
  ) async {
    final row = await _client
        .from('Monthly_Salary')
        .select('Daily_Rate, Advance_Expenses')
        .eq('Worker_ID', workerId)
        .eq('Salary_Month', '$month')
        .eq('Salary_Year', year)
        .maybeSingle();

    if (row == null) return null;

    return MonthlySalaryInputs(
      dailyRate: (row['Daily_Rate'] as num?)?.toDouble(),
      advanceExpenses: (row['Advance_Expenses'] as num?)?.toDouble(),
    );
  }

  Future<void> saveMonthlySalary({
    required WorkerOption worker,
    required int month,
    required int year,
    required int? totalJobs,
    required double? grossSalary,
    required double? totalSalary,
    required double? hostelFee,
    required double? advanceExpenses,
    required double? hourlyRate,
    required double? dailyRate,
  }) async {
    final existing = await _client
        .from('Monthly_Salary')
        .select('Monthly_Salary_ID')
        .eq('Worker_ID', worker.id)
        .eq('Salary_Month', '$month')
        .eq('Salary_Year', year)
        .maybeSingle();
    final values = {
      'Monthly_Salary_ID':
          existing?['Monthly_Salary_ID'] ??
          '${worker.id}-$year-${month.toString().padLeft(2, '0')}',
      'Worker_ID': worker.id,
      'Total_Job': totalJobs,
      'Total_Salary': totalSalary,
      'Salary_Month': '$month',
      'Salary_Year': year,
      'Gross_Salary': grossSalary,
      'Hostel_Fee': hostelFee,
      'Advance_Expenses': advanceExpenses,
      'Hourly_Rate': hourlyRate,
      'Daily_Rate': dailyRate,
    };

    await _client
        .from('Monthly_Salary')
        .upsert(values, onConflict: 'Worker_ID,Salary_Year,Salary_Month');
  }

  Future<List<WorkerOption>> getWorkers() async {
    final rows = await _client
        .from('Worker')
        .select('Worker_ID, Worker_Name, Worker_Type')
        .order('Worker_Name');
    return rows
        .map(
          (r) => WorkerOption(
            id: r['Worker_ID'] as int,
            name: r['Worker_Name'] as String,
            type: r['Worker_Type'] == 'Driver'
                ? WorkerType.driver
                : WorkerType.maid,
          ),
        )
        .toList();
  }

  /// Driver assignments in the month and completed maid jobs for one worker.
  Future<List<JobRecord>> getSalaryRecords(
    int workerId,
    int month,
    int year,
  ) async {
    final worker = await _client
        .from('Worker')
        .select('Worker_ID, Worker_Type')
        .eq('Worker_ID', workerId)
        .maybeSingle(); // null when no row
    if (worker == null) throw Exception('Worker not found');

    final start = DateTime(year, month, 1);
    final end = DateTime(
      year,
      month + 1,
      1,
    ); // Dart rolls month 13 into January
    final today = DateTime.now();

    // Query Booking directly, then look up this worker's assignments for those
    // IDs. Drivers can be assigned ahead of time, so include future dates in
    // the selected month. Maid salary remains limited to completed jobs.
    var bookingQuery = _client
        .from('Booking')
        .select('Booking_ID, Service_Date')
        .gte('Service_Date', _d(start))
        .lt('Service_Date', _d(end));

    if (worker['Worker_Type'] != 'Driver') {
      bookingQuery = bookingQuery.lte('Service_Date', _d(today));
    }

    final bookingRows = await bookingQuery;

    if (bookingRows.isEmpty) return [];

    final serviceDates = <int, DateTime>{
      for (final row in bookingRows)
        (row['Booking_ID'] as num).toInt(): DateTime.parse(
          row['Service_Date'] as String,
        ),
    };

    final assignmentRows = await _client
        .from('Assignment')
        .select('Booking_ID, Assignment_Hours')
        .eq('Worker_ID', workerId)
        .inFilter('Booking_ID', serviceDates.keys.toList());

    return assignmentRows.map((row) {
      final bookingId = (row['Booking_ID'] as num).toInt();
      return JobRecord(
        bookingId: bookingId,
        serviceDate: serviceDates[bookingId]!,
        hours: (row['Assignment_Hours'] as num?)?.toDouble(),
      );
    }).toList();
  }
}
