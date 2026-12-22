import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:housekeeping_management_system/features/finance/data/worker_salary_repository.dart';

const double kHourlyRate = 8.75;
const double kDriverDailyRate = 100.0;
const double kMaidMonthlyHostelFee = 80.0;

final workerSalaryRepositoryProvider = Provider<WorkerSalaryRepository>(
  (ref) => WorkerSalaryRepository(Supabase.instance.client),
);

class MonthlySalaryRevisionNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

final monthlySalaryRevisionProvider =
    NotifierProvider<MonthlySalaryRevisionNotifier, int>(
      MonthlySalaryRevisionNotifier.new,
    );

class SalaryResult {
  final WorkerType type;
  final int totalJobs;
  final double totalHours;
  final int totalDays;
  final double grossSalary;
  final double hostelFee;
  final double advanceExpenses;
  final double totalSalary;
  final int jobsMissingHours;
  final double? dailyRate;
  const SalaryResult({
    required this.type,
    required this.totalJobs,
    required this.totalHours,
    required this.totalDays,
    required this.grossSalary,
    required this.hostelFee,
    required this.advanceExpenses,
    required this.totalSalary,
    required this.jobsMissingHours,
    this.dailyRate,
  });
}

SalaryResult calculateSalary(
  List<JobRecord> jobs, {
  required WorkerType type,
  double hourlyRate = kHourlyRate,
  double dailyRate = kDriverDailyRate,
  double advanceExpenses = 0,
}) {
  if (type == WorkerType.driver) {
    final roundedDailyRate = (dailyRate * 100).round() / 100;
    // Count distinct dates, so several bookings on one day = one paid day
    final days = jobs
        .map(
          (j) => DateTime(
            j.serviceDate.year,
            j.serviceDate.month,
            j.serviceDate.day,
          ),
        )
        .toSet()
        .length;
    return SalaryResult(
      type: type,
      totalJobs: jobs.length,
      totalHours: 0,
      totalDays: days,
      grossSalary: days * roundedDailyRate,
      hostelFee: 0,
      advanceExpenses: 0,
      totalSalary: days * roundedDailyRate,
      jobsMissingHours: 0,
      dailyRate: roundedDailyRate,
    );
  }

  final hours = jobs.fold<double>(0, (sum, j) => sum + (j.hours ?? 0));
  final grossSalary = (hours * hourlyRate * 100).round() / 100;
  final roundedAdvance = (advanceExpenses * 100).round() / 100;
  final netSalary = grossSalary - kMaidMonthlyHostelFee - roundedAdvance;
  return SalaryResult(
    type: type,
    totalJobs: jobs.length,
    totalHours: hours,
    totalDays: 0,
    grossSalary: grossSalary,
    hostelFee: kMaidMonthlyHostelFee,
    advanceExpenses: roundedAdvance,
    totalSalary: (netSalary * 100).round() / 100,
    jobsMissingHours: jobs.where((j) => j.hours == null).length,
  );
}

class WorkerSalaryState {
  final List<WorkerOption> workers;
  final bool loading;
  final SalaryResult? result;
  final String? message; // error or "no records" text
  const WorkerSalaryState({
    this.workers = const [],
    this.loading = false,
    this.result,
    this.message,
  });
}

class WorkerSalaryNotifier extends Notifier<WorkerSalaryState> {
  @override
  WorkerSalaryState build() => const WorkerSalaryState();

  WorkerSalaryRepository get _repo => ref.read(workerSalaryRepositoryProvider);

  Future<void> loadWorkers() async {
    try {
      state = WorkerSalaryState(workers: await _repo.getWorkers());
    } catch (_) {
      state = const WorkerSalaryState(
        message: 'Could not load workers. Please try again.',
      );
    }
  }

  Future<void> calculate(
    WorkerOption worker,
    int month,
    int year, {
    double dailyRate = kDriverDailyRate,
    double advanceExpenses = 0,
  }) async {
    state = WorkerSalaryState(workers: state.workers, loading: true);
    try {
      final isDriver = worker.type == WorkerType.driver;
      final appliedDailyRate = isDriver
          ? (dailyRate * 100).round() / 100
          : null;
      final appliedHourlyRate = isDriver ? null : kHourlyRate;
      final appliedHostelFee = isDriver ? null : kMaidMonthlyHostelFee;
      final appliedAdvance = isDriver ? null : advanceExpenses;
      final jobs = await _repo.getSalaryRecords(worker.id, month, year);
      if (jobs.isEmpty) {
        await _repo.saveMonthlySalary(
          worker: worker,
          month: month,
          year: year,
          totalJobs: null,
          grossSalary: null,
          totalSalary: null,
          hostelFee: appliedHostelFee,
          advanceExpenses: appliedAdvance,
          hourlyRate: appliedHourlyRate,
          dailyRate: appliedDailyRate,
        );
        ref.read(monthlySalaryRevisionProvider.notifier).bump();
        state = WorkerSalaryState(
          workers: state.workers,
          message: worker.type == WorkerType.driver
              ? 'Pay rate saved. No assigned days were recorded for this driver in that month.'
              : 'Pay inputs saved. No completed jobs were recorded for this worker in that month.',
        );
        return;
      }
      final result = calculateSalary(
        jobs,
        type: worker.type,
        dailyRate: appliedDailyRate ?? kDriverDailyRate,
        advanceExpenses: isDriver ? 0 : advanceExpenses,
      );
      await _repo.saveMonthlySalary(
        worker: worker,
        month: month,
        year: year,
        totalJobs: isDriver ? null : result.totalJobs,
        grossSalary: result.grossSalary,
        totalSalary: result.totalSalary,
        hostelFee: appliedHostelFee,
        advanceExpenses: appliedAdvance,
        hourlyRate: appliedHourlyRate,
        dailyRate: appliedDailyRate,
      );
      ref.read(monthlySalaryRevisionProvider.notifier).bump();
      state = WorkerSalaryState(workers: state.workers, result: result);
    } catch (e) {
      state = WorkerSalaryState(
        workers: state.workers,
        message: e.toString().contains('Worker not found')
            ? 'Worker not found. Salary cannot be calculated.'
            : 'Could not calculate or save salary: $e',
      );
    }
  }
}

final workerSalaryProvider =
    NotifierProvider<WorkerSalaryNotifier, WorkerSalaryState>(
      WorkerSalaryNotifier.new,
    );
