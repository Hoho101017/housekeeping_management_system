import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/worker_salary_repository.dart';

const double kHourlyRate = 8.75;
const double kDriverDailyRate = 100.0;

final workerSalaryRepositoryProvider = Provider<WorkerSalaryRepository>(
  (ref) => WorkerSalaryRepository(Supabase.instance.client),
);

class SalaryResult {
  final WorkerType type;
  final int totalJobs;
  final double totalHours;
  final int totalDays;
  final double totalSalary;
  final int jobsMissingHours;
  final double? dailyRate;
  const SalaryResult({
    required this.type,
    required this.totalJobs,
    required this.totalHours,
    required this.totalDays,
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
}) {
  if (type == WorkerType.Driver) {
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
      totalSalary: days * dailyRate,
      jobsMissingHours: 0,
      dailyRate: dailyRate,
    );
  }

  final hours = jobs.fold<double>(0, (sum, j) => sum + (j.hours ?? 0));
  return SalaryResult(
    type: type,
    totalJobs: jobs.length,
    totalHours: hours,
    totalDays: 0,
    totalSalary: (hours * hourlyRate * 100).round() / 100,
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
    workerId,
    int month,
    int year, {
    double dailyRate = kDriverDailyRate,
  }) async {
    state = WorkerSalaryState(workers: state.workers, loading: true);
    try {
      final jobs = await _repo.getSalaryRecords(worker.id, month, year);
      if (jobs.isEmpty) {
        state = WorkerSalaryState(
          workers: state.workers,
          message: worker.type == WorkerType.Driver
              ? 'No assigned days recorded for this driver in that month.'
              : 'No completed jobs for this worker in that month, so no salary can be calculated.',
        );
        return;
      }
      state = WorkerSalaryState(
        workers: state.workers,
        result: calculateSalary(
          jobs,
          type: worker.type,
          dailyRate: worker.type == WorkerType.Driver
              ? dailyRate
              : kDriverDailyRate,
        ),
      );
    } catch (e) {
      state = WorkerSalaryState(
        workers: state.workers,
        message: e.toString().contains('Worker not found')
            ? 'Worker not found. Salary cannot be calculated.'
            : 'Could not calculate salary. Please try again.',
      );
    }
  }

}

final workerSalaryProvider =
    NotifierProvider<WorkerSalaryNotifier, WorkerSalaryState>(
      WorkerSalaryNotifier.new,
    );
